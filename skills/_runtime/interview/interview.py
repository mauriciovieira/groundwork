#!/usr/bin/env python3
"""The visual interview: a page on this machine that shows an agent's questions and sends the
answers back. One file, standard library only, Python 3.8 or newer.

    interview.py start [--dir DIR]         print {"dir", "url", "fresh"}: the live server in DIR
                                           with "fresh" false, else a new one with it true
    interview.py recap --dir DIR           read Markdown on stdin and put it before the first
                                           question; refused once a question has been posted
    interview.py post --dir DIR            read a question as JSON on stdin; print {"n"}
    interview.py wait --dir DIR -n N -t S  print question N's answer; exit 3 if none in S seconds
                                           (-t 0 only fetches: the answer a page gave while nobody
                                           waited, or exit 3)
    interview.py answer --dir DIR          read an answer typed in the conversation as JSON on
                                           stdin, {"n", "choices", "notes", "text"}, and record it
                                           on the page; exit 5 if the question already has one
    interview.py loaded --dir DIR -t S     print {"loaded": true} once a browser has loaded the page;
                                           exit 3 with {"loaded": false} if none has in S seconds
                                           (default 0: only look)
    interview.py end --dir DIR             end the interview; the page says it is over
    interview.py image --dir DIR --file F  show an image file on the page; print {"url", "path"}
    interview.py generate --dir DIR        generate an image from the prompt on stdin through
                                           OpenAI, then show it like image; print {"url", "path"}; exit 6
                                           with {"status": "unavailable", "reason"} when the call
                                           fails or the key variable is empty, with nothing shown

A question is {"skill", "body", "html", "multiple", "options": [{"id", "label", "html"}]}; both
"html" are optional text, carried as is. An answer is
{"choices": [ids], "notes": {id: text}, "text", "source"}.

The server holds the history, and the page only draws what the state carries: {"recap",
"questions", "over"}. A question carries "divider" (the skill's name) when its skill differs from
the previous question's, and "answer" once answered. An answer is final: a second one is refused.

start finds a live server only through the DIR the agent passes (the one an earlier start
printed, which the agent still has in its context). Each agent session therefore has its own
server, and a DIR that is missing, stale or unreachable starts a new one.

The server ends on its own after an hour (GROUNDWORK_INTERVIEW_IDLE_SECONDS, which the tests set
to seconds, and which server.json reports as "idle") without contact. Contact is any request that
passed the Host and secret checks: the agent's commands, and an open tab, whose once-a-second poll
of api/state is its check-in. A request that is refused never counts. "loaded" turns true when the
page itself is served to such a request, and the state carries it.

Agent-written HTML (a question's "html" and an alternative's) is shown by the page only in a frame
with an empty sandbox and nothing else (feature 0001, ADR 0002): no script, no forms, no
popups, no access to the page or its API. The frame also inherits the page's content policy, so
it can load only what this server serves: images registered with image or generate, by the
relative URL those commands print, and the page's own stylesheet rules inline. Inline SVG
works; an image from a data: URL or another site does not. Mockups are static.

The server listens on loopback only, and every request has to start its path with a secret
made for this session (feature 0001, ADR 0004). Nothing is written to disk but the session
directory (server.json and the images shown), and the directory is removed when the server stops.

An image is put in Markdown as ![what it shows](URL), with the URL the command printed. The
command also prints "path", the file it wrote inside the session directory: copy that file to
keep the image, since the directory and the file are removed when the server stops. The
server serves only images registered this way. generate reads the OpenAI key from the
environment variable that docs/groundwork/config.json names in "openai_api_key_env"
(feature 0002, ADR 0001); the key is never an argument.
"""
import argparse
import base64
import errno
import hmac
import http.client
import http.server
import json
import os
import re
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
IDLE_SECONDS = float(os.environ.get("GROUNDWORK_INTERVIEW_IDLE_SECONDS") or 3600)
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
CSP = ("default-src 'none'; script-src 'self' " + MERMAID + "; style-src 'self' 'unsafe-inline'; "  # guard:csp
       "connect-src 'self'; img-src 'self'; base-uri 'none'; form-action 'none'; "
       "frame-ancestors 'none'")

IMAGE_TYPES = {"png": "image/png", "jpeg": "image/jpeg", "webp": "image/webp", "gif": "image/gif"}
IMAGE_NAME = re.compile(r"[0-9a-f]{16}\.(png|jpeg|webp|gif)")
IMAGE_MODEL = "gpt-image-2.6-flare"
OPENAI_API = "https://api.openai.com/v1"

# Exit statuses the agent reads: nothing yet, the server is gone, the question was already
# answered, image generation cannot be had (a failed call, or a key variable that is empty).
WAITING, GONE, TAKEN, UNAVAILABLE = 3, 4, 5, 6


class State:
    def __init__(self, project=""):
        self.lock = threading.Lock()
        self.project = project
        self.recap = None
        self.questions = []
        self.images = set()
        self.generated = set()  # the images that came from the image API, which the page labels
        self.over = False
        self.loaded = False

    def snapshot(self):
        with self.lock:
            return {"recap": self.recap, "questions": self.questions, "over": self.over,
                    "loaded": self.loaded, "project": self.project,
                    "generated": sorted(self.generated)}

    def add_recap(self, text):
        """The recap goes before the first question, so it is refused once there is one."""
        with self.lock:
            if self.questions:
                return False
            self.recap = text
            return True

    def add_question(self, q):
        with self.lock:
            previous = self.questions[-1]["skill"] if self.questions else None
            divider = q["skill"] if q["skill"] and q["skill"] != previous else None
            q = dict(q, n=len(self.questions) + 1, divider=divider, answer=None)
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
            and isinstance(o.get("html"), (str, type(None))) for o in options):
        return None
    if not isinstance(q.get("html"), (str, type(None))):
        return None
    if len({o["id"] for o in options}) != len(options):
        return None
    return {"skill": str(q.get("skill", "")), "body": q["body"],
            "multiple": bool(q.get("multiple", False)),
            "html": q.get("html"),
            "options": [{"id": o["id"], "label": o["label"], "html": o.get("html")} for o in options]}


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
        self.server.last_contact = time.monotonic()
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
            if rest == "":
                with self.server.state.lock:
                    self.server.state.loaded = True
            return self.send(200, body, ctype, [("Content-Security-Policy", CSP)])
        if rest.startswith("images/"):
            name = rest[len("images/"):]
            if name not in self.server.state.images: return self.send(404, b"not found\n")  # guard:registry
            path = os.path.join(self.server.dir, "images", name)
            if not os.path.isfile(path):
                return self.send(404, b"not found\n")
            with open(path, "rb") as f:
                body = f.read()
            ctype = IMAGE_TYPES.get(name.rsplit(".", 1)[-1], "application/octet-stream")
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
        if length < 0 or length > MAX_BODY:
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

        if rest == "api/recap":
            text = data.get("body") if isinstance(data, dict) else None
            if not (isinstance(text, str) and text.strip()):
                return self.send_json(400, {"error": "a recap is Markdown text"})
            if not state.add_recap(text):
                return self.send_json(409, {"error": "a recap goes before the first question"})
            return self.send_json(200, {"recap": True})

        if rest in ("api/answer", "api/conversation-answer"):
            q = self.question(data.get("n") if isinstance(data, dict) else None)
            if q is None:
                return self.send_json(404, {"error": "no such question"})
            answer = valid_answer(q, data, "page" if rest == "api/answer" else "conversation")
            if answer is None:
                return self.send_json(400, {"error": "choices must be the question's own, one unless it is multiple"})
            code, standing = state.answer(q["n"], answer)
            return self.send_json(code, {"answer": standing})

        if rest == "api/image":
            name = data.get("name") if isinstance(data, dict) else None
            # Only a file the agent's command already wrote into this session's images/.
            if not (isinstance(name, str) and IMAGE_NAME.fullmatch(name)
                    and os.path.isfile(os.path.join(self.server.dir, "images", name))):
                return self.send_json(400, {"error": "no such image in this session"})
            with state.lock:
                state.images.add(name)
                if data.get("generated") is True:
                    state.generated.add(name)
            return self.send_json(200, {"url": "images/" + name})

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
    dir = ""
    state = State()
    last_contact = 0.0


def bind():
    for port in range(FIRST_PORT, FIRST_PORT + PORT_TRIES):
        try:
            return Server(("127.0.0.1", port), Handler)  # guard:loopback
        except OSError as e:
            if e.errno != errno.EADDRINUSE:
                raise
    sys.exit("no free port from %d to %d" % (FIRST_PORT, FIRST_PORT + PORT_TRIES - 1))


def watch(srv):
    """End the server once nothing has contacted it for the idle limit."""
    while True:
        time.sleep(min(1.0, IDLE_SECONDS / 4))
        if time.monotonic() - srv.last_contact > IDLE_SECONDS:
            srv.shutdown()
            return


def serve(d):
    srv = bind()
    srv.last_contact = time.monotonic()
    threading.Thread(target=watch, args=(srv,), daemon=True).start()
    srv.secret = secrets.token_urlsafe(24)
    srv.state = State(os.path.basename(os.getcwd()))  # start runs from the repository root
    srv.dir = d
    signal.signal(signal.SIGTERM, lambda *_: threading.Thread(target=srv.shutdown).start())
    info = os.path.join(d, "server.json")
    fd = os.open(info + ".tmp", os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600)
    with os.fdopen(fd, "w") as f:
        json.dump({"port": srv.server_port, "secret": srv.secret, "pid": os.getpid(), "idle": IDLE_SECONDS}, f)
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


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, *args):  # a 3xx then raises HTTPError with its own status
        return None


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
        try:
            return e.code, json.loads(e.read() or b"null")
        except ValueError:  # not this session's server: another one took the port
            emit({"status": "gone"}, GONE)
    except (OSError, http.client.HTTPException, ValueError):
        emit({"status": "gone"}, GONE)


def emit(obj, code=0) -> NoReturn:
    print(json.dumps(obj))
    sys.exit(code)


def live(d):
    """Whether the session in d has a server that answers and has not been ended."""
    info = read_info(d)
    if info is None:
        return False
    try:
        with OPENER.open(page_url(info) + "api/state", timeout=3) as r:
            return not json.loads(r.read()).get("over")
    except (urllib.error.URLError, ConnectionError, OSError, ValueError):
        return False


def cmd_start(args):
    if args.dir and live(args.dir):
        emit({"dir": args.dir, "url": page_url(read_info(args.dir)), "fresh": False})
    d = tempfile.mkdtemp(prefix="groundwork-interview-")
    with open(os.path.join(d, "server.log"), "w") as log:
        server = subprocess.Popen([sys.executable, "-I", os.path.abspath(__file__), "serve", "--dir", d],
                                  stdin=subprocess.DEVNULL, stdout=log, stderr=log, start_new_session=True)
    deadline = time.time() + 10
    while time.time() < deadline and server.poll() is None:
        info = read_info(d)
        if info:
            emit({"dir": d, "url": page_url(info), "fresh": True})
        time.sleep(0.05)
    with open(os.path.join(d, "server.log")) as f:
        reason = f.read().strip().splitlines()[-1:] or ["no reason given"]
    if server.poll() is None:
        server.kill()
    shutil.rmtree(d, ignore_errors=True)
    sys.exit("the interview server did not start: " + reason[0])


def cmd_post(args):
    try:
        question = json.load(sys.stdin)
    except ValueError:
        sys.exit("a question is JSON on stdin")
    code, body = call(args.dir, "POST", "api/question", question)
    if code != 200:
        sys.exit(body.get("error", "the question was refused"))
    emit(body)


def cmd_recap(args):
    code, body = call(args.dir, "POST", "api/recap", {"body": sys.stdin.read()})
    if code != 200:
        sys.exit(body.get("error", "the recap was refused"))
    emit(body)


def cmd_answer(args):
    try:
        answer = json.load(sys.stdin)
    except ValueError:
        sys.exit("an answer is JSON on stdin")
    code, body = call(args.dir, "POST", "api/conversation-answer", answer)
    if code == 409:
        emit({"status": "taken", "answer": body["answer"]}, TAKEN)
    if code != 200:
        sys.exit(body.get("error", "the answer was refused"))
    emit(body)


def cmd_loaded(args):
    deadline = time.time() + args.t
    while True:
        code, body = call(args.dir, "GET", "api/state")
        if code == 200 and body["loaded"]:
            emit({"loaded": True})
        if time.time() >= deadline:
            emit({"loaded": False}, WAITING)
        time.sleep(0.5)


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


def image_type(data):
    if data.startswith(b"\x89PNG\r\n\x1a\n"):
        return "png"
    if data.startswith(b"\xff\xd8\xff"):
        return "jpeg"
    if data.startswith(b"GIF8"):
        return "gif"
    if data[:4] == b"RIFF" and data[8:12] == b"WEBP":
        return "webp"
    return None


def show_image(d, data, generated=False):
    """Write image bytes into the session and register them with the page."""
    kind = image_type(data)
    if kind is None:
        sys.exit("not a PNG, JPEG, WebP or GIF image")
    if read_info(d) is None:
        emit({"status": "gone"}, GONE)
    images = os.path.join(d, "images")
    os.makedirs(images, mode=0o700, exist_ok=True)
    name = "%s.%s" % (secrets.token_hex(8), kind)
    path = os.path.abspath(os.path.join(images, name))
    with open(path, "wb") as f:
        f.write(data)
    code, body = call(d, "POST", "api/image", {"name": name, "generated": generated})
    if code != 200:
        sys.exit(body.get("error", "the image was refused"))
    emit(dict(body, path=path))


def cmd_image(args):
    try:
        with open(args.file, "rb") as f:
            data = f.read()
    except OSError as e:
        sys.exit("cannot read %s: %s" % (args.file, e.strerror))
    show_image(args.dir, data)


def unavailable(reason, key="") -> NoReturn:
    """Say in one line why no image can be had, and stop with the status the agent reads."""
    reason = " ".join(reason.split())
    emit({"status": "unavailable", "reason": reason.replace(key, "[key]") if key else reason}, UNAVAILABLE)


def cmd_generate(args):
    prompt = sys.stdin.read().strip()
    if not prompt:
        sys.exit("the prompt is text on stdin")
    try:
        with open(os.path.join("docs", "groundwork", "config.json")) as f:
            var = json.load(f).get("openai_api_key_env")
    except (OSError, ValueError):
        var = None
    if not var:
        sys.exit("no image key: docs/groundwork/config.json names no openai_api_key_env")
    key = os.environ.get(var)
    if not key:
        unavailable("no image key: the variable %s is empty" % var)
    # The tests point this at a stand-in on loopback, and nothing else: anything else would
    # send the key elsewhere. Only a plain http://127.0.0.1:PORT is accepted, so a value with
    # an @ in it cannot name another host.
    base = os.environ.get("GROUNDWORK_OPENAI_BASE_URL") or None
    if base:
        parts = urllib.parse.urlsplit(base)
        if not (parts.scheme == "http" and parts.hostname == "127.0.0.1" and "@" not in parts.netloc):
            sys.exit("GROUNDWORK_OPENAI_BASE_URL must be http://127.0.0.1:PORT")
    # A redirect would carry the Authorization header to wherever it points, so none is
    # followed. The stand-in is reached without a proxy; the real API uses the system's own.
    handlers = [NoRedirect] + ([urllib.request.ProxyHandler({})] if base else [])
    opener = urllib.request.build_opener(*handlers)
    base = base or OPENAI_API
    req = urllib.request.Request(
        base + "/images/generations", method="POST",
        data=json.dumps({"model": IMAGE_MODEL, "prompt": prompt, "size": args.size, "n": 1}).encode(),
        headers={"Content-Type": "application/json", "Authorization": "Bearer " + key})
    try:
        with opener.open(req, timeout=300) as r:
            data = base64.b64decode(json.load(r)["data"][0]["b64_json"])
    except urllib.error.HTTPError as e:
        try:
            reason = json.loads(e.read())["error"]["message"]
        except (ValueError, KeyError, TypeError):
            reason = "HTTP %d" % e.code
        if e.code == 401:  # the message of a refused key can quote part of it
            reason = "the key was refused (HTTP 401)"
        unavailable("image generation failed: " + reason, key)
    except (urllib.error.URLError, http.client.HTTPException, OSError, ValueError, KeyError,
            IndexError, TypeError) as e:
        unavailable("image generation failed: %s" % e, key)
    if image_type(data) is None:
        unavailable("image generation failed: the answer was not an image")
    show_image(args.dir, data, generated=True)


def cmd_end(args):
    info = read_info(args.dir)
    if info is not None:
        try:
            OPENER.open(urllib.request.Request(page_url(info) + "api/end", data=b"{}", method="POST"),
                        timeout=10).close()
        except (OSError, http.client.HTTPException):
            pass  # a server already gone has ended the interview too
    emit({"over": True})


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = p.add_subparsers(dest="cmd", required=True)
    sub.add_parser("start").add_argument("--dir")
    for name in ("post", "recap", "answer", "end", "serve"):
        sub.add_parser(name).add_argument("--dir", required=True)
    w = sub.add_parser("wait")
    w.add_argument("--dir", required=True)
    w.add_argument("-n", type=int, required=True)
    w.add_argument("-t", type=float, default=540)
    ld = sub.add_parser("loaded")
    ld.add_argument("--dir", required=True)
    ld.add_argument("-t", type=float, default=0)
    i = sub.add_parser("image")
    i.add_argument("--dir", required=True)
    i.add_argument("--file", required=True)
    g = sub.add_parser("generate")
    g.add_argument("--dir", required=True)
    g.add_argument("--size", default="1024x1024", help="WIDTHxHEIGHT, or auto")
    args = p.parse_args()
    if args.cmd == "serve":
        return serve(args.dir)
    {"start": cmd_start, "post": cmd_post, "recap": cmd_recap, "answer": cmd_answer,
     "loaded": cmd_loaded, "wait": cmd_wait, "end": cmd_end, "image": cmd_image,
     "generate": cmd_generate}[args.cmd](args)


if __name__ == "__main__":
    main()
