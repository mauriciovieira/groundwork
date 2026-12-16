# The visual interview

An interview's questions shown on a browser page on this machine, with the answers going back
to the agent.

## What exists today

A server and its page, not yet used by any skill. The agent starts a server, posts one
question at a time, and waits for the answer. The page shows the question with its
alternatives (one or several, as the agent declared), a note per alternative and a free-text
field, and sends the answer back. Ending the interview tells the page it is over, and the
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

The server listens on loopback only, on port 33333 or the next free one. Every request has to
start its path with a secret made for that session; anything else is refused.

## How a person gets here

Not yet through a skill. By hand, from an install:

```
python3 _runtime/interview/interview.py start
```

and opening the `url` it prints.

## How an agent drives it

```
./control drive visual-interview
./control prove visual-interview
```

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
