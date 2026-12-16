#!/usr/bin/env python3
"""The visual interview: a page on this machine that shows an agent's questions and sends the
answers back. One file, standard library only, Python 3.8 or newer.

    interview.py start                     start a server; print {"dir", "url", "fresh"}
    interview.py post --dir DIR            read a question as JSON on stdin; print {"n"}
    interview.py wait --dir DIR -n N -t S  print question N's answer; exit 3 if none in S seconds
    interview.py end --dir DIR             end the interview; the page says it is over

A question is {"skill", "body", "multiple", "options": [{"id", "label"}]}. An answer is
{"choices": [ids], "notes": {id: text}, "text", "source"}.

The server listens on loopback only, and every request has to start its path with a secret
made for this session (feature 0001, ADR 0004). Nothing is written to disk but the session
directory's server.json, and the directory is removed when the server stops.
"""
import argparse
import errno
import hmac
import http.server
import json
import os
import secrets
import shutil
import signal
import subprocess
import sys
import tempfile
import threading
import time
import urllib.error
import urllib.parse
import urllib.request
from typing import NoReturn

HERE = os.path.dirname(os.path.abspath(__file__))
FIRST_PORT = int(os.environ.get("GROUNDWORK_INTERVIEW_FIRST_PORT") or 33333)
PORT_TRIES = 100
MAX_BODY = 1 << 20
END_GRACE = 2.0  # seconds an open page has to learn the interview is over
STATIC = {
    "": ("page.html", "text/html; charset=utf-8"),
    "page.js": ("page.js", "text/javascript; charset=utf-8"),
    "page.css": ("page.css", "text/css; charset=utf-8"),
    "vendor/markdown-it.umd.min.js": ("vendor/markdown-it.umd.min.js", "text/javascript; charset=utf-8"),
}
MERMAID = "https://cdn.jsdelivr.net/npm/mermaid@12.4.1/dist/mermaid.min.js"
# Inline styles are allowed because a mermaid diagram is an SVG that carries its own <style>.
# Scripts stay limited to this server and the one pinned file, and with images and fonts
# limited to this server, a style cannot send anything off the machine.
CSP = ("default-src 'none'; script-src 'self' " + MERMAID + "; style-src 'self' 'unsafe-inline'; "
       "connect-src 'self'; img-src 'self'; base-uri 'none'; form-action 'none'; "
       "frame-ancestors 'none'")

# Exit statuses the agent reads.
WAITING, GONE = 3, 4


class State:
    def __init__(self):
        self.lock = threading.Lock()
        self.questions = []
        self.over = False

    def snapshot(self):
        with self.lock:
            return {"questions": self.questions, "over": self.over}

    def add_question(self, q):
        with self.lock:
            q = dict(q, n=len(self.questions) + 1, answer=None)
            self.questions.append(q)
            return q["n"]

    def answer(self, n, answer):
        """Record an answer. The first one wins; returns (status, the answer that stands)."""
        with self.lock:
            q = self.questions[n - 1]
            if q["answer"] is not None:
                return 409, q["answer"]
            q["answer"] = answer
            return 200, answer


def valid_question(q):
    if not isinstance(q, dict) or not isinstance(q.get("body"), str):
        return None
    options = q.get("options", [])
    if not isinstance(options, list) or not all(
            isinstance(o, dict) and isinstance(o.get("id"), str) and isinstance(o.get("label"), str)
            for o in options):
        return None
    if len({o["id"] for o in options}) != len(options):
        return None
    return {"skill": str(q.get("skill", "")), "body": q["body"],
            "multiple": bool(q.get("multiple", False)),
            "options": [{"id": o["id"], "label": o["label"]} for o in options]}


def valid_answer(q, a, source):
    if not isinstance(a, dict):
        return None
    ids = {o["id"] for o in q["options"]}
    choices, notes, text = a.get("choices", []), a.get("notes", {}), a.get("text", "")
    if not isinstance(choices, list) or not all(c in ids for c in choices):
        return None
    if len(set(choices)) != len(choices) or (not q["multiple"] and len(choices) > 1):
        return None
    if not isinstance(notes, dict) or not all(k in ids and isinstance(v, str) for k, v in notes.items()):
        return None
    if not isinstance(text, str):
        return None
    return {"choices": choices, "notes": {k: v for k, v in notes.items() if v}, "text": text,
            "source": source}


class Handler(http.server.BaseHTTPRequestHandler):
    server_version = "interview"
    sys_version = ""

    server: "Server"

    def log_message(self, format, *args):
        pass

    def route(self):
        """The path after the secret, or None when the request must be refused."""
        if self.headers.get("Host") != "127.0.0.1:%d" % self.server.server_port: return None  # guard:host
        path = urllib.parse.urlsplit(self.path).path
        parts = path.split("/", 2)
        if len(parts) < 3:
            return None
        if not hmac.compare_digest(parts[1].encode(), self.server.secret.encode()): return None  # guard:secret
        return parts[2]

    def send(self, code, body, ctype="text/plain; charset=utf-8", headers=()):
        self.send_response(code)
        self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        self.send_header("Referrer-Policy", "no-referrer")
        self.send_header("X-Content-Type-Options", "nosniff")
        for name, value in headers:
            self.send_header(name, value)
        self.end_headers()
        self.wfile.write(body)

    def send_json(self, code, obj):
        self.send(code, json.dumps(obj).encode(), "application/json")

    def question(self, n):
        qs = self.server.state.questions
        return qs[n - 1] if isinstance(n, int) and 1 <= n <= len(qs) else None

    def do_GET(self):
        rest = self.route()
        if rest is None:
            return self.send(403, b"forbidden\n")
        if rest in STATIC:
            name, ctype = STATIC[rest]
            with open(os.path.join(HERE, name), "rb") as f:
                body = f.read()
            return self.send(200, body, ctype, [("Content-Security-Policy", CSP)])
        if rest == "api/state":
            return self.send_json(200, self.server.state.snapshot())
        if rest == "api/answer":
            query = urllib.parse.parse_qs(urllib.parse.urlsplit(self.path).query)
            try:
                q = self.question(int(query.get("n", [""])[0]))
            except ValueError:
                q = None
            if q is None:
                return self.send_json(404, {"error": "no such question"})
            return self.send_json(200, {"answer": q["answer"]})
        return self.send(404, b"not found\n")

    def do_POST(self):
        rest = self.route()
        if rest is None:
            return self.send(403, b"forbidden\n")
        try:
            length = int(self.headers.get("Content-Length") or 0)
        except ValueError:
            return self.send_json(400, {"error": "bad length"})
        if length > MAX_BODY:
            return self.send_json(413, {"error": "too large"})
        try:
            data = json.loads(self.rfile.read(length) or b"null")
        except ValueError:
            return self.send_json(400, {"error": "not JSON"})
        state = self.server.state

        if rest == "api/question":
            q = valid_question(data)
            if q is None:
                return self.send_json(400, {"error": "a question needs a body and options with an id and a label"})
            return self.send_json(200, {"n": state.add_question(q)})

        if rest == "api/answer":
            q = self.question(data.get("n") if isinstance(data, dict) else None)
            if q is None:
                return self.send_json(404, {"error": "no such question"})
            answer = valid_answer(q, data, "page")
            if answer is None:
                return self.send_json(400, {"error": "choices must be the question's own, one unless it is multiple"})
            code, standing = state.answer(q["n"], answer)
            return self.send_json(code, {"answer": standing})

        if rest == "api/end":
            with state.lock:
                state.over = True
            threading.Timer(END_GRACE, self.server.shutdown).start()
            return self.send_json(200, {"over": True})

        return self.send(404, b"not found\n")


class Server(http.server.ThreadingHTTPServer):
    # With address reuse on, macOS lets this bind loopback beside another program already
    # listening on every interface, and the two would share the port.
    allow_reuse_address = False
    daemon_threads = True
    secret = ""
    state = State()


def bind():
    for port in range(FIRST_PORT, FIRST_PORT + PORT_TRIES):
        try:
            return Server(("127.0.0.1", port), Handler)  # guard:loopback
        except OSError as e:
            if e.errno != errno.EADDRINUSE:
                raise
    sys.exit("no free port from %d to %d" % (FIRST_PORT, FIRST_PORT + PORT_TRIES - 1))


def serve(d):
    srv = bind()
    srv.secret = secrets.token_urlsafe(24)
    srv.state = State()
    signal.signal(signal.SIGTERM, lambda *_: threading.Thread(target=srv.shutdown).start())
    info = os.path.join(d, "server.json")
    fd = os.open(info + ".tmp", os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600)
    with os.fdopen(fd, "w") as f:
        json.dump({"port": srv.server_port, "secret": srv.secret, "pid": os.getpid()}, f)
    os.replace(info + ".tmp", info)
    try:
        srv.serve_forever()
    finally:
        srv.server_close()
        shutil.rmtree(d, ignore_errors=True)


def read_info(d):
    try:
        with open(os.path.join(d, "server.json")) as f:
            return json.load(f)
    except (OSError, ValueError):
        return None


def page_url(info):
    return "http://127.0.0.1:%d/%s/" % (info["port"], info["secret"])


# Never send the session's requests through a proxy someone configured for the web.
OPENER = urllib.request.build_opener(urllib.request.ProxyHandler({}))


def call(d, method, path, body=None):
    info = read_info(d)
    if info is None:
        emit({"status": "gone"}, GONE)
    data = None if body is None else json.dumps(body).encode()
    req = urllib.request.Request(page_url(info) + path, data=data, method=method,
                                 headers={"Content-Type": "application/json"})
    try:
        with OPENER.open(req, timeout=10) as r:
            return r.status, json.loads(r.read() or b"null")
    except urllib.error.HTTPError as e:
        return e.code, json.loads(e.read() or b"null")
    except (urllib.error.URLError, ConnectionError, OSError):
        emit({"status": "gone"}, GONE)


def emit(obj, code=0) -> NoReturn:
    print(json.dumps(obj))
    sys.exit(code)


def cmd_start(args):
    d = tempfile.mkdtemp(prefix="groundwork-interview-")
    log = open(os.path.join(d, "server.log"), "w")
    subprocess.Popen([sys.executable, "-I", os.path.abspath(__file__), "serve", "--dir", d],
                     stdin=subprocess.DEVNULL, stdout=log, stderr=log, start_new_session=True)
    deadline = time.time() + 10
    while time.time() < deadline:
        info = read_info(d)
        if info:
            emit({"dir": d, "url": page_url(info), "fresh": True})
        time.sleep(0.05)
    with open(os.path.join(d, "server.log")) as f:
        sys.exit("the interview server did not start: " + f.read().strip())


def cmd_post(args):
    try:
        question = json.load(sys.stdin)
    except ValueError:
        sys.exit("a question is JSON on stdin")
    code, body = call(args.dir, "POST", "api/question", question)
    if code != 200:
        sys.exit(body.get("error", "the question was refused"))
    emit(body)


def cmd_wait(args):
    deadline = time.time() + args.t
    while True:
        code, body = call(args.dir, "GET", "api/answer?n=%d" % args.n)
        if code != 200:
            sys.exit(body.get("error", "no such question"))
        if body["answer"] is not None:
            emit(body["answer"])
        if time.time() >= deadline:
            emit({"status": "waiting"}, WAITING)
        time.sleep(0.5)


def cmd_end(args):
    call(args.dir, "POST", "api/end", {})
    emit({"over": True})


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = p.add_subparsers(dest="cmd", required=True)
    sub.add_parser("start")
    for name in ("post", "end", "serve"):
        sub.add_parser(name).add_argument("--dir", required=True)
    w = sub.add_parser("wait")
    w.add_argument("--dir", required=True)
    w.add_argument("-n", type=int, required=True)
    w.add_argument("-t", type=float, default=540)
    args = p.parse_args()
    if args.cmd == "serve":
        return serve(args.dir)
    {"start": cmd_start, "post": cmd_post, "wait": cmd_wait, "end": cmd_end}[args.cmd](args)


if __name__ == "__main__":
    main()
