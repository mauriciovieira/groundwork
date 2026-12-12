# 0003. Every question is mirrored in the conversation

## Status
Accepted

## Context
With the page open, the conversation could show one of three things per question: the whole
question, a one-line title, or nothing. Answers already count from either place, because the
person may have closed the tab or may simply have a hand on the terminal.

Mirroring the whole question has two costs. The agent writes each question twice, which
roughly doubles the token cost per question. And the terminal fills again with the text the
page exists to take out of it. A one-line title avoids both, at the price of having to look
at the page, or ask, before answering anything but the shortest question.

## Decision
The agent writes every question in full in the conversation as well as on the page: the
question, its context and its alternatives. The interview can be followed and answered from
either place without the other.

## Consequences
- The conversation holds a complete transcript of the interview, as it does today, and the
  page never becomes the only place a question exists.
- Each question costs about twice the tokens.
- What only a browser can render is referenced in the conversation, not reproduced: a
  diagram, an agent-written HTML mockup or an image appears on the page, and the conversation
  says it is there.
- Legibility is still served by the page, for whoever reads there. The terminal is no quieter
  than it was before this feature.
