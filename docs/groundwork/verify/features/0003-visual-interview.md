# The visual interview

An interview's questions shown on a browser page on this machine, with the answers going back
to the agent.

## What exists today

A server and its page, where every skill that interviews asks its questions by default
(capability 4 in `skills/_runtime/RUNTIMES.md`). The agent starts a server, posts one
question at a time, and waits for the answer. The page's heading and tab title name the
repository the server was started from. The page shows the question with its alternatives
(one or several, as the agent declared, and "Choose one or more." when several may be
chosen), a note per alternative and a free-text field, and sends the answer back. Ending the interview tells the page it is over, and the
server then stops and removes its session directory.

The page keeps the interview's history, held by the server, so reloading the tab brings it
back. History is read-only: an answered question cannot be answered again (the second answer
is refused). A divider with the skill's name appears where the skill changes, and the first
thing on a page that starts from scratch can be a recap, written to it with the `recap`
command before the first question and refused after. `start --dir DIR` against a live session
prints that same server with `"fresh": false`; a missing or dead DIR starts a new one with
`"fresh": true`.

An answer can come from the page or from the conversation, and the history shows which. The
first one wins: the later one is refused and told which answer stands (the page's reply carries
it, and the `answer` command, which records an answer typed in the conversation, exits 5 with
`{"status": "taken", "answer": ...}`). `wait -t 0` only fetches: it prints an answer given while
nobody was waiting, or exits 3. A wait that runs out of time exits 3 with
`{"status": "waiting"}`, and one against a server that has stopped exits 4 with
`{"status": "gone"}`.

The agent can tell that a browser loaded the page from the server, not from the command that
opened one: `loaded --dir DIR [-t SECONDS]` prints `{"loaded": true}` once the page has been
served to an authenticated request, and otherwise exits 3 with `{"loaded": false}` after the
seconds given (none by default, which only looks). A request without the secret or with a
foreign host never counts.

The server ends on its own after an hour with no contact, where contact is the agent's commands
or an open tab, whose page asks the server for its state every second. A tab left open
overnight therefore keeps it alive. `GROUNDWORK_INTERVIEW_IDLE_SECONDS` changes the hour; the
tests use two seconds, and the limit in force is in the session's `server.json` as `idle`.

A question's body is Markdown. Raw HTML inside it shows as text. A fenced `mermaid` block
becomes a diagram, with its source one click away. The diagram library comes from a CDN at a
pinned version with an integrity check; without the network a diagram shows as its source.

A question, and each of its alternatives, can also carry `html`: free HTML the agent wrote, shown
as the thing itself (a mockup, a comparison). The page puts it in a frame with an empty
`sandbox` attribute, so nothing in it runs script, submits a form, opens a window or reaches the
page or its API; it never becomes part of the page's own document. The frame inherits the page's
content policy, which is why it can load only what the server serves. Inside it, inline CSS and
inline SVG show, and so does an image registered with `image` or `generate`, by the relative URL
those commands print (`images/<name>`). An image from a `data:` URL or from another site does
not. Mockups are static. Each frame is captioned "Mockup drawn by the agent", and an image
`generate` made is captioned "Image generated through OpenAI" wherever the Markdown shows it
(the state lists those images as `generated`). The question's frame is 24em tall and an
alternative's 16em, and the person can drag either taller.

The server listens on loopback only, on port 33333 or the next free one. Every request has to
start its path with a secret made for that session; anything else is refused.

## How a person gets here

Through any skill that interviews: `survey`, `triage`, `verify`,
`improve-codebase-architecture`, `brainstorm`, `setup`, `inception`, and the present-and-quiz
step of `to-issues`. The agent opens the page, says in one line where it is and that "ask me
here" keeps the questions in the conversation, and also writes each question in full in the
conversation. One page carries across hand-offs within a session, with a divider per skill.
When no browser loads the page within 30 seconds the questions move to the conversation; the
person brings them back by saying "use the page" or by answering on the page.
`"visual_interview": false` in `docs/groundwork/config.json` turns the page off for the
repository; an absent key means on.

By hand, from an install:

```
python3 _runtime/interview/interview.py start
```

and opening the `url` it prints.

## How an agent drives it

```
./control drive visual-interview
./control prove visual-interview
```

The frame boundary is proven twice. The suite reads the page the server serves and fails on a
frame without an empty `sandbox`, and it runs copies of the page with the attribute removed or
loosened, and with the content policy loosened, to see each of those checks fail. By hand, in
Chrome: post a question whose `html` holds a `<script>` that rewrites its own text and posts an
answer, open the page, and look; the script's text is unchanged and `wait -t 0` still exits 3.

Observable outcome: from the installed copy, a server starts on loopback; a request without
the secret is refused; a posted question appears in the page's state; an answer sent the way
the page sends it is what the wait command prints; and after the end the page is told the
interview is over and the server goes away.

Needs `python3` and `curl`. Without them the drive reports the feature not verifiable.

## Is the page available

```
sh _runtime/interview/available.sh
```

Prints `available` and exits 0, or prints one line `unavailable: <reason>` and exits 1. The
interview then happens in the conversation and the agent passes the reason on. It is `sh`
because `python3` may be what is missing. It reports unavailable for no `python3`, for one
older than 3.8, and, on macOS, for the system stub without the Command Line Tools, without
ever running that stub.

## Known failure modes

- The sandbox and the content policy are two layers, and either alone keeps inline script out.
  A browser that ignored both would let the agent's HTML answer for the person. Only the
  Chrome engine was observed here.

- The unavailable case is proven in CI only with stand-ins for `python3` and `xcode-select`.
  A real Mac without the Command Line Tools is not reproduced there, so the first run on one
  is the real test.

- Diagrams need the CDN. Offline, behind a filter that blocks it, or if the CDN ever serves
  different bytes for the pinned version, the integrity check fails quietly and every diagram
  shows as its source. Nothing else on the page depends on the network.
- A port closed moments ago can still be held by the operating system, so a new session may
  take the port after it. That is the intended "next free port", not a fault.
- Proxy variables in the environment would send requests for `127.0.0.1` to the proxy. The
  agent's command and `control` both bypass proxies for this reason.
