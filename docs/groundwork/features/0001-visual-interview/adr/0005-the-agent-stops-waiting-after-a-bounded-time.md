# 0005. The agent stops waiting after a bounded time

## Status
Accepted

## Context
A runtime limits how long one command may block (ten minutes in Claude Code), so waiting for
an answer happens in slices, and each slice that ends empty costs a model turn. The person
may answer in seconds or leave for the night. Three behaviours were considered:

- **Wait forever, in slices.** The agent continues the moment an answer arrives, and burns
  tokens on every empty slice while the person is away.
- **Wait for a bounded time, then stop.**
- **Never wait.** The agent ends its turn after every question. The person answers on the
  page and nudges the conversation every time, which undoes the goal of not going back to the
  terminal.

## Decision
The agent waits in slices for about 30 minutes in total, a figure to be tuned in use, then
stops and says so in the conversation. The server keeps accepting the answer and holds it.
When the person says anything in the conversation, the agent fetches the held answer and
continues.

groundwork ships only a neutral wait command. How a runtime runs it is the runtime's own
business: one that can wake the agent when a background command finishes may do that instead
of waiting in slices.

## Consequences
- Being away costs nothing.
- After a long absence there is one extra step: answer on the page, then say something in the
  conversation.
- The server has to outlive the agent's turn and hold an answer nobody is waiting for yet.
- The background wake-up path was verified during the build in Claude Code: a `wait` run as
  a background command woke the agent when the person answered on the page, and the agent
  went on from there.
