# 0004. The interview server answers only its own machine, behind a session secret

## Status
Accepted

## Context
An answer that arrives through the page steers an agent that has tools on the person's
machine. Whoever can deliver an answer to the server answers in the person's place. Without
protection that includes any web site open in another browser tab, which can fire a request
at a local port unseen; other machines on the network; and anything that can make the server
read a file it should not.

A remote session (SSH, cloud, container) pulls the other way. The browser is on a different
machine from the server, and listening on the network would let the person open the page
directly. That was considered as a configuration switch and rejected: it exposes the channel
that steers the agent to the network, protected only by a code in a URL that travels
unencrypted.

## Decision
- The server listens on the loopback interface only. No setting makes it listen on the
  network.
- A random secret is created with each server and carried in the URL the agent opens. A
  request without it is refused.
- The server serves only what the agent registered: the page, and the image files the agent
  pointed to. It never resolves an arbitrary path on disk.

## Consequences
- Another web site, another machine and another local session cannot answer an interview.
- A remote session reaches the page through port forwarding, or the interview falls back to
  the conversation.
- The page's URL is different in every session and is not worth bookmarking.
- Each protection needs a test that fails when the protection is removed: a request without
  the secret, a request for a file that was never registered, and the address the server
  binds to.
