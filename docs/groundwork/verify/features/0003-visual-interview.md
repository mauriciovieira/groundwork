# The visual interview

An interview's questions shown on a browser page on this machine, with the answers going back
to the agent.

## What exists today

A server and its page, not yet used by any skill. The agent starts a server, posts one
question at a time, and waits for the answer. The page shows the question with its
alternatives (one or several, as the agent declared), a note per alternative and a free-text
field, and sends the answer back. Ending the interview tells the page it is over, and the
server then stops and removes its session directory.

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

## Known failure modes

- A port closed moments ago can still be held by the operating system, so a new session may
  take the port after it. That is the intended "next free port", not a fault.
- Proxy variables in the environment would send requests for `127.0.0.1` to the proxy. The
  agent's command and `control` both bypass proxies for this reason.
