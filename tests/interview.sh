# Visual interview tests for tests/run.sh. Sourced, not executed.
#
# These start the real server and drive it through the agent's command and over
# HTTP, the way the page does. Every protection from feature 0001's ADR 0004 is
# also run against a copy of the server with that protection removed, and the
# copy has to fail: a guard nobody has seen fail is not known to guard anything.

group "Visual interview"

IV_DIR=skills/_runtime/interview
# Ports far from the default, so a real interview on this machine is left alone.
IV_BASE=43333

iv_tmp=$(mktemp -d "${TMPDIR:-/tmp}/iv-tests.XXXXXX")
iv_pids=""
iv_cleanup() {
  # Every server the tests start keeps its session directory under iv_tmp.
  # A server may have ended itself already, and run.sh has set -e: a failed kill must not end the suite.
  for f in "$iv_tmp"/groundwork-interview-*/server.json; do
    [ -f "$f" ] && kill "$(jq -r .pid "$f")" 2>/dev/null || :
  done
  for p in $iv_pids; do kill "$p" 2>/dev/null || :; done
  rm -rf "$iv_tmp"
  return 0
}
trap iv_cleanup EXIT

# iv_start <interview.py> <first port> [idle seconds]: start a server, print its
# session dir. It runs in a command substitution, so it records nothing in this
# shell; TMPDIR is what lets the cleanup above find the server anyway.
iv_start() {
  TMPDIR="$iv_tmp" GROUNDWORK_INTERVIEW_FIRST_PORT=$2 GROUNDWORK_INTERVIEW_IDLE_SECONDS=${3:-} \
    python3 -I "$1" start | jq -r .dir
}
# iv_post <dir> <json>: the agent's command posts a question; prints its number.
iv_post() { printf '%s' "$2" | python3 -I "$IV_PY" post --dir "$1" | jq -r .n; }
# iv_page_answer <dir> <json>: answer the way the page does; prints the status code.
iv_page_answer() {
  iv_code -X POST -H 'Content-Type: application/json' -d "$2" "$(iv_page_url "$1")api/answer"
}
iv_state() { curl -s --noproxy '*' "$(iv_page_url "$1")api/state"; }
iv_port() { jq -r .port "$1/server.json"; }
iv_base_url() { printf 'http://127.0.0.1:%s' "$(iv_port "$1")"; }
iv_page_url() { printf '%s/%s/' "$(iv_base_url "$1")" "$(jq -r .secret "$1/server.json")"; }
iv_code() { curl -s --noproxy '*' -o /dev/null -w '%{http_code}' "$@"; }

# Every address listening on a port, as the operating system reports it.
iv_listeners() {
  if command -v ss >/dev/null 2>&1; then
    ss -Hltn "sport = :$1" | awk '{print $4}'
  elif command -v lsof >/dev/null 2>&1; then
    lsof -nP -iTCP:"$1" -sTCP:LISTEN 2>/dev/null | awk 'NR>1 {print $9}'
  else
    echo "no-tool"
  fi
}

# The checks below return a status instead of recording a result, so the same
# check runs against the real server and against a copy with its guard removed.
iv_refuses_without_secret() {
  base=$(iv_base_url "$1")
  [ "$(iv_code "$base/")" = 403 ] && [ "$(iv_code "$base/not-the-secret/")" = 403 ] \
    && [ "$(iv_code "$base/not-the-secret/api/state")" = 403 ]
}
iv_refuses_foreign_host() {
  [ "$(iv_code -H "Host: attacker.example:$(iv_port "$1")" "$(iv_page_url "$1")")" = 403 ]
}
iv_listens_on_loopback_only() {
  [ "$(iv_listeners "$(iv_port "$1")" | sort -u)" = "127.0.0.1:$(iv_port "$1")" ]
}
# An image id nobody registered, a path that climbs out of images/, and a real file in
# images/ that was never registered: all refused, with a valid secret.
iv_refuses_unregistered() {
  mkdir -p "$1/images" && printf 'x' > "$1/images/0123456789abcdef.png"
  page=$(iv_page_url "$1")
  [ "$(iv_code "${page}images/ffffffffffffffff.png")" = 404 ] \
    && [ "$(iv_code --path-as-is "${page}images/../server.json")" = 404 ] \
    && [ "$(iv_code "${page}images/..%2fserver.json")" = 404 ] \
    && [ "$(iv_code "${page}images/0123456789abcdef.png")" = 404 ]
}

# Agent-written HTML lives in a frame with an empty sandbox (feature 0001, ADR 0002), and that
# is what keeps it from running script or answering for the person. The check reads the page
# the server serves: every line that makes a frame also sets an empty sandbox, there is a
# frame at all, nothing in the page or its script names an allow- token, and the page's own
# markup holds no frame.
iv_frames_sandboxed() {
  iv_js=$(curl -s --noproxy '*' "$(iv_page_url "$1")page.js")
  iv_pg=$(curl -s --noproxy '*' "$(iv_page_url "$1")")
  iv_fr=$(printf '%s\n' "$iv_js" | grep -v '^[[:space:]]*//' | grep 'iframe' || true)
  [ -n "$iv_fr" ] && [ -z "$(printf '%s\n' "$iv_fr" | grep -v 'sandbox: ""' || true)" ] \
    && ! printf '%s\n%s\n' "$iv_js" "$iv_pg" | grep -q 'allow-' \
    && ! printf '%s' "$iv_pg" | grep -qi 'iframe'
}
# The page's response lets no inline script run and no script come from anywhere but this server
# and the one pinned diagram file: no inline, no eval, no data: or blob:, and nothing loosened
# for a frame.
iv_csp_blocks_inline_script() {
  iv_csp=$(curl -s --noproxy '*' -D - -o /dev/null "$(iv_page_url "$1")" | grep -i '^content-security-policy:' || true)
  printf '%s' "$iv_csp" | grep -qi "default-src 'none'" \
    && printf '%s' "$iv_csp" | grep -qi "script-src 'self' https://" \
    && ! printf '%s' "$iv_csp" | grep -qi "script-src[^;]*unsafe-\|script-src[^;]*data:\|script-src[^;]*blob:\|script-src-\|frame-src\|child-src"
}

# iv_guard_bites <guard> <check> <perl edit> [file]: a copy of the server with the guarded
# line of that file (interview.py unless another is named) edited must fail <check>.
iv_guard_bites() {
  m="$iv_tmp/mutant-$1"
  cp -R "$IV_DIR" "$m"
  perl -i -ne "$3" "$m/${4:-interview.py}"
  if cmp -s "$IV_DIR/${4:-interview.py}" "$m/${4:-interview.py}"; then
    fail "no line is tagged guard:$1, so removing it changed nothing"
    return 0
  fi
  md=$(iv_start "$m/interview.py" $((IV_BASE + 50))) || { fail "the server without its $1 guard did not start"; return 0; }
  if "$2" "$md"; then
    fail "removing the $1 guard is not caught: $2 still passes"
  else
    pass "removing the $1 guard makes $2 fail"
  fi
  python3 -I "$m/interview.py" end --dir "$md" >/dev/null 2>&1 || true
}

if ! command -v python3 >/dev/null 2>&1; then
  printf '  SKIP python3 is not installed, so the visual interview was not tested\n'
elif ! command -v curl >/dev/null 2>&1; then
  printf '  SKIP curl is not installed, so the visual interview was not tested\n'
else
  IV_PY="$IV_DIR/interview.py"
  D=$(iv_start "$IV_PY" "$IV_BASE") || D=""

  if [ -z "$D" ] || [ ! -f "$D/server.json" ]; then
    fail "the interview server starts and records where it listens"
  else
    pass "the interview server starts and records where it listens"
    PAGE=$(iv_page_url "$D")

    if [ "$(stat -c '%a' "$D" 2>/dev/null || stat -f '%Lp' "$D")" = 700 ]; then
      pass "the session directory is private to its owner"
    else
      fail "the session directory can be read by other users"
    fi

    # ------------------------------------------------ one question, one answer
    q='{"skill":"survey","body":"Which one?","multiple":false,
        "options":[{"id":"a","label":"Alpha"},{"id":"b","label":"Beta"}]}'
    n=$(printf '%s' "$q" | python3 -I "$IV_PY" post --dir "$D" | jq -r .n)
    if [ "$n" = 1 ]; then pass "posting a question returns its number"
    else fail "posting a question returned '$n', expected 1"; fi

    shown=$(curl -s --noproxy '*' "${PAGE}api/state" | jq -r '.questions[0].body')
    if [ "$shown" = "Which one?" ]; then pass "the page's state carries the posted question"
    else fail "the page's state shows '$shown'"; fi
    # The server was started from the repository root, the way an agent runs it.
    project=$(curl -s --noproxy '*' "${PAGE}api/state" | jq -r .project)
    if [ "$project" = "$(basename "$(pwd)")" ]; then pass "the page's state names the repository the interview is about"
    else fail "the page's state names the project '$project'"; fi

    code=$(iv_code -X POST -H 'Content-Type: application/json' \
      -d '{"n":1,"choices":["b"],"notes":{"b":"closer"},"text":"because"}' "${PAGE}api/answer")
    if [ "$code" = 200 ]; then pass "the page can answer the question"
    else fail "answering from the page returned $code"; fi

    got=$(python3 -I "$IV_PY" wait --dir "$D" -n 1 -t 5 \
      | jq -c '[.choices, .notes.b, .text, .source]' 2>/dev/null || true)
    if [ "$got" = '[["b"],"closer","because","page"]' ]; then
      pass "the wait command prints the answer the page sent"
    else
      fail "the wait command printed '$got'"
    fi

    code=$(iv_code -X POST -H 'Content-Type: application/json' \
      -d '{"n":1,"choices":["a","b"],"notes":{},"text":""}' "${PAGE}api/answer")
    if [ "$code" = 400 ] || [ "$code" = 409 ]; then
      pass "two choices on a single-choice question are refused"
    else
      fail "two choices on a single-choice question returned $code"
    fi

    # ------------------------------------------------------------ protections
    if iv_refuses_without_secret "$D"; then pass "a request without the session secret is refused"
    else fail "a request without the session secret was served"; fi

    if iv_refuses_foreign_host "$D"; then pass "a request naming another host is refused"
    else fail "a request naming another host was served"; fi

    if [ "$(iv_code "$PAGE")" = 200 ] && [ "$(iv_code "${PAGE}page.js")" = 200 ]; then
      pass "the page and its script are served with the secret"
    else
      fail "the page or its script is refused even with the secret"
    fi

    # --path-as-is: curl would otherwise resolve the ".." itself and never send it.
    if [ "$(iv_code --path-as-is "${PAGE}../interview.py")" = 404 ] \
       && [ "$(iv_code "${PAGE}..%2finterview.py")" = 404 ] \
       && [ "$(iv_code "${PAGE}interview.py")" = 404 ] && [ "$(iv_code "${PAGE}server.json")" = 404 ]; then
      pass "nothing but the page and its API is served"
    else
      fail "a path outside the page and its API was served"
    fi

    if [ "$(iv_listeners "$(iv_port "$D")")" = no-tool ]; then
      printf '  SKIP neither ss nor lsof is installed, so the listening address was not observed\n'
    elif iv_listens_on_loopback_only "$D"; then
      pass "the operating system shows the server on loopback only"
    else
      fail "the server listens beyond loopback" "$(iv_listeners "$(iv_port "$D")")"
    fi

    headers=$(curl -s --noproxy '*' -D - -o /dev/null "$PAGE")
    if printf '%s' "$headers" | grep -qi "^content-security-policy: default-src 'none'" \
       && printf '%s' "$headers" | grep -qi '^referrer-policy: no-referrer'; then
      pass "the page is served with a strict content policy and no referrer"
    else
      fail "the page lacks its content policy or referrer policy"
    fi

    # The diagram library's one pinned URL is the only script allowed off this server.
    mermaid=$(grep -o 'https://cdn\.jsdelivr\.net/npm/mermaid@[^"]*' "$IV_DIR/page.html" || true)
    script_src=$(printf '%s' "$headers" | grep -i '^content-security-policy:' | grep -o "script-src [^;]*" || true)
    if [ -n "$mermaid" ] && [ "$script_src" = "script-src 'self' $mermaid" ]; then
      pass "the content policy allows the diagram library's pinned URL and no other remote script"
    else
      fail "the content policy's scripts are '$script_src'"
    fi

    if iv_csp_blocks_inline_script "$D"; then
      pass "the page's response carries a content policy that allows no inline script"
    else
      fail "the page's content policy allows inline script or loosens it for a frame"
    fi
    if iv_frames_sandboxed "$D"; then
      pass "the page makes frames only with an empty sandbox, and its markup holds none"
    else
      fail "the page makes a frame without an empty sandbox, or names an allow- token"
    fi
    # HTML the agent sent is only ever handed to the frame: the one place the page reads those fields.
    js_html=$(grep -n '\.html\b' "$IV_DIR/page.js" | grep -v 'frame(' || true)
    check_empty "the page reads agent HTML only to hand it to a frame" "$js_html"

    lib="$IV_DIR/vendor/markdown-it.umd.min.js"
    if [ -f "$lib" ] && curl -s --noproxy '*' "${PAGE}vendor/markdown-it.umd.min.js" | cmp -s - "$lib"; then
      pass "the page's Markdown library is served from the plugin, not the network"
    else
      fail "the vendored Markdown library is not served with the page"
    fi

    # ----------------------------------------------------------------- images
    # The PNG signature is all the type check reads.
    png="$iv_tmp/pixel.png"
    printf '\211PNG\r\n\032\nrest' > "$png"
    shown=$(python3 -I "$IV_PY" image --dir "$D" --file "$png")
    url=$(printf '%s' "$shown" | jq -r .url)
    kept_path=$(printf '%s' "$shown" | jq -r .path)
    if [ -f "$kept_path" ] && cmp -s "$kept_path" "$png" && [ "$(dirname "$kept_path")" = "$D/images" ]; then
      pass "the image command prints the path of the file it wrote, in the session's images"
    else
      fail "the image command printed path '$kept_path' for '$shown'"
    fi
    if [ -n "$url" ] && curl -s --noproxy '*' "$PAGE$url" | cmp -s - "$png"; then
      pass "an image file the agent registers is served to the page"
    else
      fail "a registered image is not served (url '$url')"
    fi
    if iv_refuses_unregistered "$D"; then
      pass "an unknown image, a path out of the images, and an unregistered file are refused"
    else
      fail "the server serves an image nobody registered"
    fi

    # A stand-in for OpenAI's image API on loopback: it logs each request and answers
    # with the same PNG, base64-encoded the way the real API returns it. While the file
    # api.mode exists it answers from it instead: "bad" is a 200 that is not an image,
    # "redirect" a 302 to /followed, "401 text" is the message of a 401 error, and anything
    # else the message of a 429. A GET is logged too, so a followed redirect shows.
    api_log="$iv_tmp/api.log"; : > "$api_log"
    api_mode="$iv_tmp/api.mode"
    api_port=$((IV_BASE + 30))
    python3 -I -c 'import base64, http.server, json, os, sys
png = base64.b64encode(open(sys.argv[2], "rb").read()).decode()
class H(http.server.BaseHTTPRequestHandler):
    def log_message(self, *a): pass
    def do_POST(self):
        body = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
        with open(sys.argv[3], "a") as f:
            f.write(json.dumps({"path": self.path, "auth": self.headers.get("Authorization"), "body": body}) + "\n")
        code, data = 200, {"data": [{"b64_json": png}]}
        if os.path.exists(sys.argv[4]):
            mode = open(sys.argv[4]).read().strip()
            if mode == "redirect":
                self.send_response(302)
                self.send_header("Location", "/followed")
                self.send_header("Content-Length", "0")
                self.end_headers()
                return
            if mode == "bad":
                data = {"data": [{"b64_json": base64.b64encode(b"not an image").decode()}]}
            else:
                code = 401 if mode.startswith("401 ") else 429
                data = {"error": {"message": mode.replace("401 ", "", 1)}}
        out = json.dumps(data).encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(out)))
        self.end_headers()
        self.wfile.write(out)
    def do_GET(self):
        with open(sys.argv[3], "a") as f:
            f.write(json.dumps({"path": self.path, "auth": self.headers.get("Authorization"), "body": None}) + "\n")
        out = json.dumps({"data": [{"b64_json": png}]}).encode()
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(out)))
        self.end_headers()
        self.wfile.write(out)
http.server.HTTPServer(("127.0.0.1", int(sys.argv[1])), H).serve_forever()' "$api_port" "$png" "$api_log" "$api_mode" &
    iv_pids="$iv_pids $!"
    i=0; while [ -z "$(iv_listeners "$api_port")" ] && [ $i -lt 50 ]; do i=$((i + 1)); sleep 0.1; done

    # Each project is a directory with its own config, the way generate finds it.
    iv_project() { mkdir -p "$iv_tmp/$1/docs/groundwork" && printf '%s\n' "$2" > "$iv_tmp/$1/docs/groundwork/config.json"; }
    # iv_generate <project> <key> [port]: generate against the stand-in, or against another port.
    iv_generate() {
      (cd "$iv_tmp/$1" && printf 'a login screen' | IV_TEST_IMAGE_KEY=$2 \
        GROUNDWORK_OPENAI_BASE_URL="http://127.0.0.1:${3:-$api_port}" python3 -I "$ROOT/$IV_PY" generate --dir "$D")
    }
    ROOT=$(pwd)
    iv_project keyed '{"openai_api_key_env": "IV_TEST_IMAGE_KEY"}'
    made=$(iv_generate keyed test-key-123)
    url=$(printf '%s' "$made" | jq -r .url)
    made_path=$(printf '%s' "$made" | jq -r .path)
    if [ -f "$made_path" ] && cmp -s "$made_path" "$png" && [ "$(dirname "$made_path")" = "$D/images" ]; then
      pass "the generate command prints the path of the file it wrote, in the session's images"
    else
      fail "the generate command printed path '$made_path' for '$made'"
    fi
    if [ -n "$url" ] && [ "$url" != null ] && curl -s --noproxy '*' "$PAGE$url" | cmp -s - "$png"; then
      pass "generate writes the image the API returned and the page serves it"
    else
      fail "generate did not put the API's image on the page (url '$url')"
    fi
    # The page labels a generated image as generated, so it is never taken for a mockup or a file.
    listed=$(iv_state "$D" | jq -c '.generated' 2>/dev/null || true)
    if [ "$listed" = "[\"${url#images/}\"]" ]; then
      pass "the state lists the generated image as generated, and not the one the image command showed"
    else
      fail "the state lists '$listed' as generated, expected only ${url#images/}"
    fi
    sent=$(jq -c '[.path, .auth, .body.prompt, .body.n]' "$api_log" 2>/dev/null || true)
    if [ "$sent" = '["/images/generations","Bearer test-key-123","a login screen",1]' ]; then
      pass "generate sends one request carrying the key from the variable the config names"
    else
      fail "generate sent '$sent'"
    fi
    iv_project unkeyed '{}'
    iv_project empty '{"openai_api_key_env": "IV_TEST_IMAGE_KEY"}'
    rc=0; iv_generate unkeyed test-key-123 >/dev/null 2>&1 || rc=$?
    if [ "$rc" != 0 ] && [ "$rc" != 6 ] && [ "$(grep -c . "$api_log")" = 1 ]; then
      pass "with no variable named, generate refuses without a connection and without the unavailable status"
    else
      fail "generate with no variable named ended with status $rc"
    fi

    # What the agent reads when generation cannot be had: status 6 and one line on stdout,
    # and nothing registered: a file is written only to be registered, so the count of files
    # in the session's images must not move.
    iv_images_seen() { ls "$D/images" | wc -l | tr -d ' '; }
    before=$(iv_images_seen); asked=$(grep -c . "$api_log")
    rc=0; out=$(iv_generate empty "" 2>/dev/null) || rc=$?
    if [ "$rc" = 6 ] && [ "$(printf '%s\n' "$out" | wc -l | tr -d ' ')" = 1 ] \
       && [ "$(printf '%s' "$out" | jq -r .status)" = unavailable ] \
       && printf '%s' "$out" | jq -r .reason | grep -q 'IV_TEST_IMAGE_KEY is empty' \
       && [ "$(grep -c . "$api_log")" = "$asked" ] && [ "$(iv_images_seen)" = "$before" ]; then
      pass "with the variable named but empty, generate exits 6 with a one-line reason and opens no connection"
    else
      fail "generate with an empty variable ended with status $rc and '$out'"
    fi
    printf 'You exceeded your current quota, check your plan.\n' > "$api_mode"
    rc=0; out=$(iv_generate keyed test-key-123 2>/dev/null) || rc=$?
    if [ "$rc" = 6 ] && [ "$(printf '%s\n' "$out" | wc -l | tr -d ' ')" = 1 ] \
       && [ "$(printf '%s' "$out" | jq -r .status)" = unavailable ] \
       && printf '%s' "$out" | jq -r .reason | grep -q 'exceeded your current quota' \
       && [ "$(grep -c . "$api_log")" = $((asked + 1)) ] && [ "$(iv_images_seen)" = "$before" ]; then
      pass "when the API answers with an error, generate exits 6 with a one-line reason and registers nothing"
    else
      fail "generate against an API error ended with status $rc and '$out'"
    fi
    # An error message that repeats the key must not carry it into what the agent reads.
    printf 'Incorrect key test-key-123 supplied\n' > "$api_mode"
    rc=0; out=$(iv_generate keyed test-key-123 2>&1) || rc=$?
    if [ "$rc" = 6 ] && ! printf '%s' "$out" | grep -q 'test-key-123'; then
      pass "a reason that would repeat the key does not"
    else
      fail "generate printed the key in its reason: '$out'"
    fi
    printf '401 Incorrect API key provided: sk-****wxyz\n' > "$api_mode"
    rc=0; out=$(iv_generate keyed test-key-123 2>&1) || rc=$?
    if [ "$rc" = 6 ] && printf '%s' "$out" | grep -q 'refused' && ! printf '%s' "$out" | grep -q 'wxyz'; then
      pass "a refused key is reported as refused, without the part of it the API echoes"
    else
      fail "generate against a refused key printed '$out'"
    fi
    printf 'bad\n' > "$api_mode"
    rc=0; out=$(iv_generate keyed test-key-123 2>/dev/null) || rc=$?
    if [ "$rc" = 6 ] && [ "$(printf '%s' "$out" | jq -r .status)" = unavailable ] && [ "$(iv_images_seen)" = "$before" ]; then
      pass "an answer that is not an image is unavailable too, and registers nothing"
    else
      fail "generate against a non-image answer ended with status $rc and '$out'"
    fi
    rm -f "$api_mode"
    # A port nothing listens on: the call itself fails.
    rc=0; out=$(iv_generate keyed test-key-123 $((IV_BASE + 31)) 2>/dev/null) || rc=$?
    if [ "$rc" = 6 ] && [ "$(printf '%s\n' "$out" | wc -l | tr -d ' ')" = 1 ] \
       && [ "$(printf '%s' "$out" | jq -r .status)" = unavailable ] && [ "$(iv_images_seen)" = "$before" ]; then
      pass "when the call cannot be made, generate exits 6 with a one-line reason and registers nothing"
    else
      fail "generate against a closed port ended with status $rc and '$out'"
    fi
    iv_generate keyed test-key-123 >/dev/null 2>&1 || true
    if [ "$(iv_images_seen)" != "$before" ]; then
      pass "generate works again once the API does, so a failure leaves nothing behind"
    else
      fail "generate did not work after the API recovered"
    fi
    # The address override exists for this stand-in alone. A value that starts like loopback
    # but names another host after an @ is refused before any connection is opened.
    asked=$(grep -c . "$api_log")
    rc=0; (cd "$iv_tmp/keyed" && printf 'x' | IV_TEST_IMAGE_KEY=test-key-123 \
      GROUNDWORK_OPENAI_BASE_URL="http://127.0.0.1:1@127.0.0.1:$api_port" \
      python3 -I "$ROOT/$IV_PY" generate --dir "$D") >/dev/null 2>&1 || rc=$?
    if [ "$rc" = 1 ] && [ "$(grep -c . "$api_log")" = "$asked" ]; then
      pass "a test API address that is not plainly loopback is refused before any connection"
    else
      fail "generate with a disguised API address ended with status $rc"
    fi
    # A redirect would carry the key's header to wherever it points, so it is not followed.
    printf 'redirect\n' > "$api_mode"
    rc=0; out=$(iv_generate keyed test-key-123 2>/dev/null) || rc=$?
    rm -f "$api_mode"
    if [ "$rc" = 6 ] && ! grep -q '"/followed"' "$api_log"; then
      pass "generate does not follow a redirect, which would carry the key elsewhere"
    else
      fail "generate followed a redirect (status $rc, '$out')"
    fi
    check_empty "the generate command takes no argument that could carry a key" \
      "$(python3 -I "$IV_PY" generate --help | grep -i 'key\|token\|secret' || true)"
    for p in $iv_pids; do kill "$p" 2>/dev/null; wait "$p" 2>/dev/null || true; done
    iv_pids=""

    # ------------------------------------------------------------------ ports
    # The next free port, not necessarily the next number: a port a recent run
    # closed can still be held by the operating system for a short while.
    D2=$(iv_start "$IV_PY" "$(iv_port "$D")") || D2=""
    if [ -n "$D2" ] && [ "$(iv_port "$D2")" -gt "$(iv_port "$D")" ]; then
      pass "a second session takes the next free port"
    else
      fail "a second session did not move past port $(iv_port "$D")"
    fi
    [ -n "$D2" ] && { python3 -I "$IV_PY" end --dir "$D2" >/dev/null || true; }

    # A listener on every interface holding the port, with address reuse on:
    # with Python's default, macOS still lets the server bind loopback beside it.
    taken=$((IV_BASE + 20))
    python3 -I -c 'import socket, sys, time
s = socket.socket(); s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
s.bind(("", int(sys.argv[1]))); s.listen(); time.sleep(30)' "$taken" &
    iv_pids="$iv_pids $!"
    i=0; while [ -z "$(iv_listeners "$taken")" ] && [ $i -lt 50 ]; do i=$((i + 1)); sleep 0.1; done
    D3=$(iv_start "$IV_PY" "$taken") || D3=""
    if [ -n "$D3" ] && [ "$(iv_port "$D3")" != "$taken" ]; then
      pass "the server never shares a port another program holds"
    else
      fail "the server bound port $taken beside another listener"
    fi
    [ -n "$D3" ] && { python3 -I "$IV_PY" end --dir "$D3" >/dev/null || true; }
    for p in $iv_pids; do kill "$p" 2>/dev/null; wait "$p" 2>/dev/null || true; done
    iv_pids=""

    D4=$(iv_start "$IV_PY" "") || D4=""
    p4=$( [ -n "$D4" ] && iv_port "$D4" || echo 0)
    if [ "$p4" -ge 33333 ] && [ "$p4" -lt 33433 ]; then
      pass "by default the server tries port 33333 first"
    else
      fail "by default the server took port $p4"
    fi
    [ -n "$D4" ] && { python3 -I "$IV_PY" end --dir "$D4" >/dev/null || true; }

    # --------------------------------------------------- guards that must bite
    iv_guard_bites secret iv_refuses_without_secret '/guard:secret/ or print'
    iv_guard_bites host iv_refuses_foreign_host '/guard:host/ or print'
    iv_guard_bites loopback iv_listens_on_loopback_only 's/127\.0\.0\.1/0.0.0.0/ if /guard:loopback/; print'
    iv_guard_bites registry iv_refuses_unregistered '/guard:registry/ or print'
    iv_guard_bites sandbox iv_frames_sandboxed 's/sandbox: "",? ?// if /guard:sandbox/; print' page.js
    iv_guard_bites sandbox-loosened iv_frames_sandboxed 's/sandbox: ""/sandbox: "allow-scripts"/ if /guard:sandbox/; print' page.js
    iv_guard_bites csp iv_csp_blocks_inline_script "s/script-src 'self'/script-src 'unsafe-inline' 'self'/ if /guard:csp/; print"

    # -------------------------------------------------------------------- end
    python3 -I "$IV_PY" end --dir "$D" >/dev/null || true
    if [ "$(curl -s --noproxy '*' "${PAGE}api/state" | jq -r .over)" = true ]; then
      pass "after the end, the page is told the interview is over"
    else
      fail "after the end, the page is not told the interview is over"
    fi
    i=0; while [ -d "$D" ] && [ $i -lt 60 ]; do i=$((i + 1)); sleep 0.1; done
    if [ ! -d "$D" ] && [ "$(iv_code "$PAGE")" = 000 ]; then
      pass "the ended server stops and leaves nothing behind"
      if [ ! -e "$kept_path" ] && [ ! -e "$made_path" ]; then
        pass "the files the image and generate commands wrote are gone after the end"
      else
        fail "an image file survived the end of the interview"
      fi
    else
      fail "the ended server is still running or left its directory"
    fi
    rc=0; out=$(python3 -I "$IV_PY" end --dir "$D" 2>/dev/null) || rc=$?
    if [ "$rc" = 0 ] && [ "$(printf '%s' "$out" | jq -r .over)" = true ]; then
      pass "ending an interview whose server has already stopped is not an error"
    else
      fail "a second end ended with status $rc and '$out'"
    fi
  fi

  # ---------------------------------------------------------------- history
  # A server of its own, so what the earlier tests posted does not count.
  H=$(iv_start "$IV_PY" $((IV_BASE + 60))) || H=""
  if [ -z "$H" ]; then
    fail "the history tests could not start a server"
  else
    two='{"skill":"survey","body":"%s","multiple":false,"options":[{"id":"a","label":"Alpha"},{"id":"b","label":"Beta"}]}'
    # shellcheck disable=SC2059
    iv_post "$H" "$(printf "$two" First)" >/dev/null
    # A session whose recorded port now belongs to another session's server, which refuses
    # its secret in plain text: that is a server gone, not a crash.
    mkdir -p "$iv_tmp/stale" && jq '.secret = "not-this-one"' "$H/server.json" > "$iv_tmp/stale/server.json"
    rc=0; out=$(python3 -I "$IV_PY" wait --dir "$iv_tmp/stale" -n 1 -t 0 2>/dev/null) || rc=$?
    if [ "$rc" = 4 ] && [ "$(printf '%s' "$out" | jq -r .status)" = gone ]; then
      pass "another session's server on the recorded port counts as gone"
    else
      fail "against another session's server the command ended with status $rc and '$out'"
    fi
    iv_page_answer "$H" '{"n":1,"choices":["a"],"notes":{},"text":"one"}' >/dev/null
    # shellcheck disable=SC2059
    iv_post "$H" "$(printf "$two" Second)" >/dev/null
    iv_page_answer "$H" '{"n":2,"choices":["b"],"notes":{},"text":"two"}' >/dev/null
    got=$(iv_state "$H" | jq -c '[.questions[] | [.n, .body, .answer.choices[0], .answer.text]]' 2>/dev/null || true)
    if [ "$got" = '[[1,"First","a","one"],[2,"Second","b","two"]]' ]; then
      pass "after two answered questions, the state lists both in order with their answers"
    else
      fail "the state after two answers is '$got'"
    fi
    # The tab was closed and opened again: a new request sees the same history.
    if [ "$(iv_state "$H" | jq -c '[.questions[] | .n]')" = "[1,2]" ]; then
      pass "history is held by the server, so a reloaded tab gets it back"
    else
      fail "a second look at the state lost the history"
    fi

    code=$(iv_page_answer "$H" '{"n":1,"choices":["b"],"notes":{},"text":"changed my mind"}')
    kept=$(iv_state "$H" | jq -c '[.questions[0].answer.choices[0], .questions[0].answer.text]' 2>/dev/null || true)
    if [ "$code" = 409 ] && [ "$kept" = '["a","one"]' ]; then
      pass "an answer sent to a question that already has one is refused and changes nothing"
    else
      fail "a second answer to question 1 returned $code and left '$kept'"
    fi

    # shellcheck disable=SC2059
    iv_post "$H" "$(printf "$two" Third | sed 's/"survey"/"inception"/')" >/dev/null
    got=$(iv_state "$H" | jq -c '[.questions[] | .divider]' 2>/dev/null || true)
    if [ "$got" = '["survey",null,"inception"]' ]; then
      pass "a question posted under a different skill puts a divider in the state"
    else
      fail "the dividers in the state are '$got'"
    fi

    # ----------------------------------------------------------- starting again
    here=$(TMPDIR="$iv_tmp" GROUNDWORK_INTERVIEW_FIRST_PORT=$((IV_BASE + 60)) python3 -I "$IV_PY" start --dir "$H")
    if [ "$(printf '%s' "$here" | jq -c '[.dir, .url, .fresh]')" = "$(jq -nc --arg d "$H" --arg u "$(iv_page_url "$H")" '[$d, $u, false]')" ]; then
      pass "starting against a live server returns that same server and says it is not new"
    else
      fail "starting against a live server returned '$here'"
    fi
    elsewhere=$(TMPDIR="$iv_tmp" GROUNDWORK_INTERVIEW_FIRST_PORT=$((IV_BASE + 60)) python3 -I "$IV_PY" start --dir "$iv_tmp/no-such-session")
    plain=$(TMPDIR="$iv_tmp" GROUNDWORK_INTERVIEW_FIRST_PORT=$((IV_BASE + 60)) python3 -I "$IV_PY" start)
    if [ "$(printf '%s' "$elsewhere" | jq -r .fresh)" = true ] && [ "$(printf '%s' "$plain" | jq -r .fresh)" = true ] \
       && [ "$(printf '%s' "$elsewhere" | jq -r .dir)" != "$H" ] && [ "$(printf '%s' "$plain" | jq -r .dir)" != "$H" ]; then
      pass "a new server, or one that cannot be reached, says it is new"
    else
      fail "start said '$elsewhere' and '$plain'"
    fi
    for x in "$elsewhere" "$plain"; do python3 -I "$IV_PY" end --dir "$(printf '%s' "$x" | jq -r .dir)" >/dev/null 2>&1 || true; done
    python3 -I "$IV_PY" end --dir "$H" >/dev/null || true
  fi

  # ------------------------------------------------------------------ recap
  R=$(iv_start "$IV_PY" $((IV_BASE + 61))) || R=""
  if [ -z "$R" ]; then
    fail "the recap tests could not start a server"
  else
    printf '## Decided so far\n\n- the page is local' | python3 -I "$IV_PY" recap --dir "$R" >/dev/null 2>&1 || true
    iv_post "$R" '{"skill":"survey","body":"Next?","options":[]}' >/dev/null
    got=$(iv_state "$R" | jq -c '[(keys_unsorted | first), .recap, .questions[0].body]' 2>/dev/null || true)
    if [ "$got" = '["recap","## Decided so far\n\n- the page is local","Next?"]' ]; then
      pass "a recap posted to a new page comes first in the state, ahead of the first question"
    else
      fail "the state with a recap is '$got'"
    fi
    if printf 'too late' | python3 -I "$IV_PY" recap --dir "$R" >/dev/null 2>&1; then
      fail "a recap was accepted after the first question"
    else
      pass "a recap is refused once a question is on the page"
    fi
    python3 -I "$IV_PY" end --dir "$R" >/dev/null || true
  fi

  # ------------------------------------------------------- agent-written HTML
  # HTML sent with a question or an alternative is carried as "html" and nowhere else, so the
  # page can put those fields, and only those, in a frame (feature 0001, ADR 0002).
  F=$(iv_start "$IV_PY" $((IV_BASE + 66))) || F=""
  if [ -z "$F" ]; then
    fail "the HTML tests could not start a server"
  else
    iv_post "$F" '{"skill":"survey","body":"Which layout?","html":"<h1>Page</h1>",
      "options":[{"id":"a","label":"Alpha","html":"<p>A</p>"},{"id":"b","label":"Beta"}]}' >/dev/null
    got=$(iv_state "$F" | jq -c '.questions[0] | [.html, .options[0].html, .options[1].html]' 2>/dev/null || true)
    if [ "$got" = '["<h1>Page</h1>","<p>A</p>",null]' ]; then
      pass "HTML posted with a question, and with an alternative, comes back in the state as html"
    else
      fail "the state carries '$got' for the HTML of a question and its alternatives"
    fi
    if printf '%s' '{"body":"x","html":5,"options":[]}' | python3 -I "$IV_PY" post --dir "$F" >/dev/null 2>&1 \
       || printf '%s' '{"body":"x","options":[{"id":"a","label":"A","html":["x"]}]}' | python3 -I "$IV_PY" post --dir "$F" >/dev/null 2>&1; then
      fail "HTML that is not text was accepted"
    else
      pass "HTML that is not text is refused"
    fi
    python3 -I "$IV_PY" end --dir "$F" >/dev/null || true
  fi

  # ---------------------------------------------------------------- answers
  A=$(iv_start "$IV_PY" $((IV_BASE + 62))) || A=""
  if [ -z "$A" ]; then
    fail "the answer tests could not start a server"
  else
    one='{"skill":"survey","body":"Pick","multiple":false,"options":[{"id":"a","label":"Alpha"},{"id":"b","label":"Beta"}]}'
    iv_post "$A" "$one" >/dev/null
    rc=0; out=$(python3 -I "$IV_PY" wait --dir "$A" -n 1 -t 1) || rc=$?
    if [ "$rc" = 3 ] && [ "$(printf '%s' "$out" | jq -r .status)" = waiting ]; then
      pass "a wait with a short limit ends with the documented no-answer-yet status"
    else
      fail "a wait with nothing to return ended with status $rc and '$out'"
    fi

    # Nobody is waiting: the answer is held until a fetch that does not wait asks for it.
    iv_page_answer "$A" '{"n":1,"choices":["a"],"notes":{},"text":"held"}' >/dev/null
    rc=0; out=$(python3 -I "$IV_PY" wait --dir "$A" -n 1 -t 0) || rc=$?
    if [ "$rc" = 0 ] && [ "$(printf '%s' "$out" | jq -c '[.choices, .text, .source]')" = '[["a"],"held","page"]' ]; then
      pass "an answer given while nobody waits is returned by a later fetch that does not wait"
    else
      fail "the fetch of a held answer ended with status $rc and '$out'"
    fi

    # An answer typed in the conversation is recorded on the page, with where it came from.
    iv_post "$A" "$one" >/dev/null
    printf '{"n":2,"choices":["b"],"notes":{"b":"typed"},"text":"here"}' | python3 -I "$IV_PY" answer --dir "$A" >/dev/null 2>&1 || true
    got=$(iv_state "$A" | jq -c '.questions[1].answer | [.choices, .notes.b, .text, .source]' 2>/dev/null || true)
    if [ "$got" = '[["b"],"typed","here","conversation"]' ]; then
      pass "an answer recorded from the conversation appears in the state with its source"
    else
      fail "the state shows '$got' for an answer from the conversation"
    fi

    # Both answer: the first is kept and the second is told which one won, in both orders.
    iv_post "$A" "$one" >/dev/null
    iv_page_answer "$A" '{"n":3,"choices":["a"],"notes":{},"text":"page first"}' >/dev/null
    rc=0; out=$(printf '{"n":3,"choices":["b"],"notes":{},"text":"late"}' | python3 -I "$IV_PY" answer --dir "$A") || rc=$?
    if [ "$rc" = 5 ] && [ "$(printf '%s' "$out" | jq -c '[.status, .answer.source, .answer.text]')" = '["taken","page","page first"]' ] \
       && [ "$(iv_state "$A" | jq -r '.questions[2].answer.source')" = page ]; then
      pass "when the page answered first, the conversation is told so and the page's answer stands"
    else
      fail "a late answer from the conversation ended with status $rc and '$out'"
    fi
    iv_post "$A" "$one" >/dev/null
    printf '{"n":4,"choices":["a"],"notes":{},"text":"typed first"}' | python3 -I "$IV_PY" answer --dir "$A" >/dev/null 2>&1 || true
    late=$(curl -s --noproxy '*' -w ' %{http_code}' -X POST -H 'Content-Type: application/json' \
      -d '{"n":4,"choices":["b"],"notes":{},"text":"late"}' "$(iv_page_url "$A")api/answer")
    if [ "$(printf '%s' "${late% *}" | jq -c '.answer | [.source, .text]')" = '["conversation","typed first"]' ] && [ "${late##* }" = 409 ]; then
      pass "when the conversation answered first, the page is told so and the conversation's answer stands"
    else
      fail "a late answer from the page got '$late'"
    fi

    # A server that stopped, here without a chance to clean up after itself.
    kill -9 "$(jq -r .pid "$A/server.json")"
    rc=0; out=$(python3 -I "$IV_PY" wait --dir "$A" -n 5 -t 2) || rc=$?
    if [ "$rc" = 4 ] && [ "$(printf '%s' "$out" | jq -r .status)" = gone ]; then
      pass "a wait against a server that has stopped ends with its own distinct status"
    else
      fail "a wait against a stopped server ended with status $rc and '$out'"
    fi
  fi

  # ------------------------------------------------------------ a browser is here
  L=$(iv_start "$IV_PY" $((IV_BASE + 63))) || L=""
  if [ -z "$L" ]; then
    fail "the page-load tests could not start a server"
  else
    rc=0; out=$(python3 -I "$IV_PY" loaded --dir "$L") || rc=$?
    before="$rc $(printf '%s' "$out" | jq -c .loaded 2>/dev/null || true)"
    # None of these is a page load: no secret, a foreign host, a file that is not the page.
    iv_code "$(iv_base_url "$L")/" >/dev/null
    iv_code -H "Host: attacker.example:$(iv_port "$L")" "$(iv_page_url "$L")" >/dev/null
    iv_code "$(iv_page_url "$L")page.css" >/dev/null
    rc=0; out=$(python3 -I "$IV_PY" loaded --dir "$L") || rc=$?
    unloaded="$rc $(printf '%s' "$out" | jq -c .loaded 2>/dev/null || true)"
    iv_code "$(iv_page_url "$L")" >/dev/null
    rc=0; out=$(python3 -I "$IV_PY" loaded --dir "$L") || rc=$?
    after="$rc $(printf '%s' "$out" | jq -c .loaded 2>/dev/null || true)"
    if [ "$before" = "3 false" ] && [ "$unloaded" = "3 false" ] && [ "$after" = "0 true" ]; then
      pass "the server reports not loaded until one authenticated page load, and loaded after"
    else
      fail "loaded was '$before', then '$unloaded' after requests that load nothing, then '$after'"
    fi
    # Started with no setting at all, so this is the default.
    if [ "$(jq -r '.idle == 3600' "$L/server.json" 2>/dev/null || true)" = true ]; then
      pass "the default idle limit is an hour"
    else
      fail "the default idle limit is '$(jq -r .idle "$L/server.json" 2>/dev/null || true)' seconds"
    fi
    python3 -I "$IV_PY" end --dir "$L" >/dev/null || true
  fi

  # --------------------------------------------------------------- idle limit
  # Two servers with a limit of two seconds. One is left alone and, for the whole run, asked
  # for things it must not count as contact. The other is visited the way an open tab does it.
  I1=$(iv_start "$IV_PY" $((IV_BASE + 64)) 2) || I1=""
  I2=$(iv_start "$IV_PY" $((IV_BASE + 65)) 2) || I2=""
  if [ -z "$I1" ] || [ -z "$I2" ]; then
    fail "the idle tests could not start their servers"
  else
    base1=$(iv_base_url "$I1"); port1=$(iv_port "$I1"); secret1=$(jq -r .secret "$I1/server.json")
    i=0
    while [ $i -lt 12 ]; do
      # Once the first server is gone these fail to connect, which is the point.
      iv_code "$base1/" >/dev/null || true
      iv_code "$base1/not-the-secret/api/state" >/dev/null || true
      iv_code -H "Host: attacker.example:$port1" "$base1/$secret1/api/state" >/dev/null || true
      iv_code "$(iv_page_url "$I2" 2>/dev/null)api/state" >/dev/null || true
      i=$((i + 1)); sleep 0.5
    done
    if [ ! -d "$I1" ] && [ "$(iv_code "$base1/")" = 000 ]; then
      pass "with the idle limit at two seconds, the server exits on its own, whatever unauthenticated requests arrive"
    else
      fail "a server with a two second idle limit was still running after six seconds"
    fi
    if [ "$(iv_code "$(iv_page_url "$I2")api/state")" = 200 ]; then
      pass "a tab that keeps checking in keeps the server alive past that limit"
    else
      fail "a server visited every half second ended with a two second idle limit"
    fi
    i=0; while [ -d "$I2" ] && [ $i -lt 100 ]; do i=$((i + 1)); sleep 0.1; done
    if [ ! -d "$I2" ]; then pass "once the tab stops checking in, that server ends too"
    else fail "the visited server never ended after the visits stopped"; fi
  fi

  # A server that cannot start says so at once and leaves no session directory behind.
  mkdir -p "$iv_tmp/nostart"
  t0=$(date +%s); rc=0
  TMPDIR="$iv_tmp/nostart" GROUNDWORK_INTERVIEW_FIRST_PORT=70000 python3 -I "$IV_PY" start >/dev/null 2>&1 || rc=$?
  t1=$(date +%s)
  if [ "$rc" != 0 ] && [ -z "$(ls -A "$iv_tmp/nostart")" ] && [ $((t1 - t0)) -lt 5 ]; then
    pass "a server that cannot start fails at once and leaves no session directory"
  else
    fail "a failed start ended with status $rc after $((t1 - t0))s, leaving: $(ls -A "$iv_tmp/nostart")"
  fi

  # ------------------------------------------------------------- the page
  css="$IV_DIR/page.css"
  if grep -q 'font: 20px' "$css" && grep -q 'max-width: 70ch' "$css" \
     && grep -q 'color-scheme: light dark' "$css"; then
    pass "the page sets 20px text, lines of about 70 characters, and follows light or dark"
  else
    fail "the page's typography is not the standard the PRD fixes"
  fi
  check_empty "the page loads no font" \
    "$(grep -n '@font-face\|@import\|url(' "$css" 2>&1 || true)"

  remote=$(grep -o '<script [^>]*src="https:[^>]*>' "$IV_DIR/page.html" || true)
  if [ "$(printf '%s' "$remote" | grep -c .)" = 1 ] \
     && printf '%s' "$remote" | grep -Eq 'src="https://cdn\.jsdelivr\.net/npm/mermaid@[0-9]+\.[0-9]+\.[0-9]+/dist/mermaid\.min\.js"' \
     && printf '%s' "$remote" | grep -Eq 'integrity="sha384-[A-Za-z0-9+/]{64}"' \
     && printf '%s' "$remote" | grep -q 'crossorigin="anonymous"'; then
    pass "the page loads the diagram library from one pinned URL with an integrity check"
  else
    fail "the page's remote scripts are not one pinned, integrity-checked diagram library" "$remote"
  fi
  # The page cannot be run here, so this only shows it reads what the server now carries.
  # The poll is the tab's check-in, so it has to repeat well inside the idle limit.
  if grep -q 'fetch("api/state"' "$IV_DIR/page.js" && grep -q 'setTimeout(poll, 1000)' "$IV_DIR/page.js"; then
    pass "an open page checks in with the server every second"
  else
    fail "the page's check-in is not a repeating request to the server"
  fi
  if grep -q 'a\.source' "$IV_DIR/page.js"; then
    pass "the page shows where each answer came from"
  else
    fail "the page does not show where an answer came from"
  fi
  if grep -q 'state\.recap' "$IV_DIR/page.js" && grep -q 'q\.divider' "$IV_DIR/page.js"; then
    pass "the page draws the recap and a divider from the state"
  else
    fail "the page does not read the recap or the dividers from the state"
  fi
  if grep -q 'markdownit({ html: false' "$IV_DIR/page.js"; then
    pass "the page renders Markdown with raw HTML switched off"
  else
    fail "the page's Markdown renderer does not switch raw HTML off"
  fi
  if grep -q 'Contains an image generated through OpenAI' "$IV_DIR/page.js" \
     && grep -q 'html.includes("images/" + name)' "$IV_DIR/page.js"; then
    pass "a frame that shows a generated image is captioned as generated, not as a mockup"
  else
    fail "a generated image inside a frame is captioned as a mockup"
  fi
  # One failed check-in must not stop the tab for good, or an open tab would stop counting.
  if grep -q 'setTimeout(poll, 3000)' "$IV_DIR/page.js"; then
    pass "a tab keeps checking in after the server fails to answer once"
  else
    fail "a tab stops checking in after one failed request"
  fi
  if grep -q '"Choose one or more."' "$IV_DIR/page.js"; then
    pass "a question that takes several alternatives says so in words"
  else
    fail "a multiple-choice question does not say that more than one may be chosen"
  fi
  if grep -q 'Mockup drawn by the agent' "$IV_DIR/page.js" && grep -q 'state\.generated' "$IV_DIR/page.js" \
     && grep -q 'Image generated through OpenAI' "$IV_DIR/page.js"; then
    pass "the page labels agent HTML as a mockup and a generated image as generated"
  else
    fail "the page does not tell a mockup from a generated image"
  fi
  if grep -q 'state\.project' "$IV_DIR/page.js" && grep -q 'document\.title' "$IV_DIR/page.js"; then
    pass "the page puts the repository's name in its heading and title"
  else
    fail "the page does not show which repository the interview is about"
  fi
fi

# ------------------------------------------------------------- availability

group "Visual interview availability"

# The check is plain sh because python3 may be what is missing. Each case runs
# it with a PATH that holds only stand-ins, so what it sees is what the case
# says and nothing from this machine leaks in. A stand-in python3 records being
# run, and the case where Python must not run asserts that it did not.
IV_AVAIL="$IV_DIR/available.sh"

# av_tool <dir> <name> <shell body>: a stand-in executable named <name> in <dir>.
av_tool() {
  mkdir -p "$1"
  printf '#!/bin/sh\n%s\n' "$3" >"$1/$2"
  chmod +x "$1/$2"
}
# av_run <PATH> [system python3]: run the check with only that PATH; sets
# av_out and av_status.
av_run() {
  av_status=0
  av_out=$(PATH="$1" GROUNDWORK_SYSTEM_PYTHON3="${2:-/usr/bin/python3}" /bin/sh "$IV_AVAIL" 2>&1) || av_status=$?
}
# av_unavailable <description>: the last run reported the page unavailable, in
# one line, with a failing status.
av_unavailable() {
  if [ "$av_status" -ne 0 ] && [ "$(printf '%s\n' "$av_out" | wc -l)" -eq 1 ] \
     && [ "${av_out#unavailable: }" != "$av_out" ]; then
    pass "$1"
  else
    fail "$1" "status $av_status, output: $av_out"
  fi
}

av_root="$iv_tmp/avail"
mkdir -p "$av_root/empty"

av_run "$av_root/empty"
av_unavailable "with no python3 on the path, the page is unavailable with a one-line reason"

av_tool "$av_root/old" python3 'echo "Python 3.7.9"'
av_run "$av_root/old"
av_unavailable "with a python3 older than 3.8, the page is unavailable with a one-line reason"

av_tool "$av_root/two" python3 'echo "Python 2.7.18" >&2'
av_run "$av_root/two"
av_unavailable "with python 2 as python3, the page is unavailable with a one-line reason"

# A python3 standing in for the macOS stub, which offers to install the Command
# Line Tools when it is run. The probe is a stand-in xcode-select that fails.
av_tool "$av_root/stub" python3 "echo ran >\"$av_root/stub-ran\"; echo 'Python 3.9.6'"
av_tool "$av_root/stub" xcode-select 'exit 2'
av_run "$av_root/stub" "$av_root/stub/python3"
av_unavailable "without the Command Line Tools, the page is unavailable"
if [ ! -e "$av_root/stub-ran" ]; then
  pass "without the Command Line Tools, python3 is never run"
else
  fail "without the Command Line Tools, python3 was run and would raise the installer prompt"
fi

# The check must also be able to say yes, or every case above passes vacuously.
av_tool "$av_root/clt" python3 'echo "Python 3.9.6"'
av_tool "$av_root/clt" xcode-select 'echo /Library/Developer/CommandLineTools'
av_run "$av_root/clt" "$av_root/clt/python3"
if [ "$av_status" -eq 0 ]; then
  pass "with the Command Line Tools and python3 3.8 or newer, the page is available"
else
  fail "with the Command Line Tools and python3 3.8 or newer, the page is unavailable" "$av_out"
fi

# A python3 that is not the system stub never needs the probe.
av_tool "$av_root/own" python3 'echo "Python 3.12.1"'
av_tool "$av_root/own" xcode-select 'exit 2'
av_run "$av_root/own"
if [ "$av_status" -eq 0 ]; then
  pass "a python3 that is not the system stub is not held back by the Command Line Tools probe"
else
  fail "a python3 that is not the system stub was refused for want of the Command Line Tools" "$av_out"
fi
