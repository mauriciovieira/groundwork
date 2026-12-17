# 0001. Visual interview

## Problem

groundwork's interviews happen inside the terminal conversation today. For the person
answering, that is tiring:

- Reading is hard. Small type and running terminal text are far less pleasant than a page
  with comfortable typography.
- There is no way to see the whole. The history of questions and decisions only exists by
  scrolling the terminal up.
- Answers are limited. There is no room to annotate, write longer free text, or mark several
  things at once.
- Options show up as short labels, not as the thing itself.

## Users

Whoever drives the specification of a feature with groundwork and answers its interviews, on
any runtime that loads the skills (Claude Code, Codex and the rest).

## Goals

In priority order:

1. **Legibility.** Read the questions and their context on a browser page with comfortable
   typography, instead of in the terminal.
2. **Seeing the whole.** The interview's history of questions and decisions stays visible on
   the same page, by scrolling.
3. **Rich answers.** Annotate, write longer free text, and mark several things at once.
4. **Seeing the real options.** Secondary to the three above.

In every case the agent receives the answers without the person copying anything back into
the terminal.

## Non-goals

- **The HTML is not an artifact.** The page is ephemeral and is never saved to the
  repository. All record keeping stays in Markdown, as today: `prd.md`, ADRs and the glossary.
- **No second record.** The transcript of questions and answers is not kept once the server
  stops. A stored transcript would drift from the Markdown the moment someone edits a PRD by
  hand.

## Acceptance criteria

- Nothing the feature ships inside `skills/` names a tool, environment variable or syntax of
  a specific runtime. The agent's side comes down to running a shell command and reading the
  answer. (ADR 0001)
- `skills/_runtime/RUNTIMES.md` describes the visual interview as the fourth capability: what
  groundwork needs, how to satisfy it, and the degraded path. (ADR 0001)
- On a runtime that does not offer the capability, the interview happens in the conversation,
  as it does today. (ADR 0001)
- The server and the agent's command are one Python file that uses only the standard
  library, shipped under `skills/_runtime/`. `python3` 3.8 or newer is a prerequisite of the
  page and of nothing else in groundwork. (project ADR 0001, in `docs/groundwork/adr/`)
- Where `python3` is missing, the interview happens in the conversation and the agent says
  why in one line. Checking for it never raises an installer prompt, which matters on macOS.
  (project ADR 0001)
- Every sequence of questions goes to the page. Today that means the `interview-loop`
  technique (which covers `survey`, `triage`, `verify` and `improve-codebase-architecture`),
  `brainstorm`, `setup`, `inception`, and the present-and-quiz step of `to-issues`.
- The boundary is written down where the capability is described: a sequence of questions
  goes to the page, a single confirmation stays in the conversation.
- One exception to that boundary: while an interview's page is open, its closing goes to the
  page too. The summary of what changed and the hand-off confirmation appear there, and only
  then does the page end.
- Within one agent session, the same page carries across hand-offs between skills that
  interview. History accumulates, with a divider per skill. The page ends when the chain
  reaches a skill that does not interview, or when the person declines the hand-off.
- The page is the default wherever the capability is available. A documented key in
  `docs/groundwork/config.json`, `"visual_interview": false`, turns it off for a repository,
  and asking in the conversation
  ("ask me here") turns it off for one session. An absent key means on, and `setup` lists the
  key in the config shape it writes.
- Every time a page opens, the conversation says so in one line, including how to turn it
  off. The CHANGELOG entry for the release announces the new default.
- The agent learns whether the page opened from the page itself, not from the command that
  opens a browser: the server knows when a browser has loaded the page. If none has within a
  short window (about 30 seconds, to be tuned in use), the agent says so, shows the URL, and
  asks the question in the conversation. This is what makes a remote session safe, where a
  browser can appear to open with nobody looking at it.
- That fallback holds for the rest of the session: the agent does not retry the page on every
  question. The person can switch back by opening the URL and saying so ("use the page"), or
  by answering the pending question there.
- "Comfortable typography" is a fixed standard, not a setting: body text at 20 pixels, lines
  of about 70 characters, light or dark following the system, and the system's own fonts, so
  no font is downloaded. The page has no size control of its own; the browser's zoom still
  works. Every question can be answered with the keyboard alone.
- The page still asks one question at a time. Each question takes three kinds of answer
  together: its alternatives (the agent declares single or multiple choice, and the page says
  in words when more than one may be chosen), a free-text
  field that is always present, and a note per alternative, hidden until the person opens it.
  The per-alternative note is what makes partial agreement expressible.
- The agent sends Markdown by default, and one fixed page template shipped with groundwork
  renders it with the same typography every time. A fenced `mermaid` block renders as a
  diagram. (ADR 0002)
- Markdown is rendered in the browser by a library shipped with the plugin. The diagram
  library loads from a CDN, at a pinned version with an integrity check. Without a network
  connection a diagram shows as its source and everything else works. (project ADR 0001)
- Third-party code shipped with the plugin sits in one `vendor/` directory, byte-identical
  to its upstream release at a pinned version. The punctuation scan in `tests/run.sh` skips
  that directory and nothing else. (project ADR 0002)
- The agent may also send free HTML for a question or an alternative, such as a mockup or a
  side-by-side comparison. It renders inside an isolated frame that cannot run script or
  reach the surrounding page, so nothing the agent sends can answer on the person's behalf.
  (ADR 0002) The page labels it as a mockup the agent drew, and labels an image generated
  through feature 0002 as generated, so the person never takes one for the other.
- The page names the repository the interview is about, so a person with more than one
  session open knows which one is asking.
- The page can show an image file the agent points to, in a question or in an alternative.
  That is all this feature does about images: it is what makes feature 0002 possible without
  changing the page.
- While the page waits for an answer, an answer typed in the conversation counts too,
  question by question, without switching the page off. The agent records it on the page as
  the answer to that question, so the history stays whole, and moves on. If both arrive, the
  first one wins and the page shows where it came from.
- With the page open, the agent still writes every question in full in the conversation:
  question, context and alternatives. The interview can be followed and answered from either
  place. What only a browser can render (a diagram, an HTML mockup, an image) is referenced
  in the conversation rather than reproduced. (ADR 0003)
- Each agent session has its own server and its own page. The server tries port 33333 and,
  if that is taken, the next free one, so parallel sessions (two worktrees, an agent in each)
  both get a page without any configuration.
- The server listens on the loopback interface only, and no setting changes that. A remote
  session reaches the page through port forwarding or falls back to the conversation.
  (ADR 0004)
- Every request must carry a random secret that is created with the server and placed in the
  URL the agent opens. A request without it is refused, so another web site cannot answer in
  the person's place. (ADR 0004)
- The server serves only the page and the image files the agent registered, never an
  arbitrary path on disk. (ADR 0004)
- The agent waits for an answer for about 30 minutes in total (to be tuned in use), then
  stops and says so in the conversation. The page keeps accepting the answer and the server
  holds it. When the person says anything in the conversation, the agent fetches the held
  answer and continues. (ADR 0005)
- groundwork ships only a neutral wait command. A runtime that can wake the agent when a
  background command finishes may use that instead of waiting in slices. (ADR 0005)
- The server ends when the agent ends the interview, and the page then shows that it is
  over. It also ends on its own after about an hour with no contact (to be tuned in use),
  where contact means the agent or an open tab, which checks in with the server periodically.
  A session killed mid-interview therefore leaves no server behind for long, while a tab left
  open overnight keeps the server alive and the morning's answer is accepted.
- If the server has ended by the time the person returns, the agent starts a new page with
  the recap and asks the pending question again.
- History on the page is read-only. To revisit an earlier question the person says so in the
  current answer, and the agent reopens that branch the normal way, writing a superseding ADR
  where one applies. There is one way to change your mind, and it leaves a trace.
- History is held by the server, not by the browser: closing and reopening the tab within a
  session brings it back.
- When the page starts from scratch (a new agent session, or the server died mid-interview),
  it opens with a recap the agent writes from the Markdown record (`prd.md`, ADRs, glossary),
  placed before the first question. It is a summary of decisions, not the original
  conversation.
- `tests/run.sh` gains a group that starts the real server and drives it through the agent's
  command. It covers the port falling through to the next free one, an answer held until the
  agent fetches it, the first answer winning, the server ending on its own after the idle
  limit, and the page's check-in being noticed. Each protection of ADR 0004 has a test that
  fails when the protection is removed. The group needs `python3`, which CI has.
- The README's section on other runtimes lists four host-dependent things instead of three,
  and the README names `python3` as the page's prerequisite.
- The verify feature map (`docs/groundwork/verify/features/`) gains an entry for the visual
  interview in the same change that ships it.

## Out of scope

- **Single confirmations.** A hand-off offer, the `quick` log line, `code-review` confirming
  its diff range. They stay in the conversation: switching windows to answer one word costs
  more than it saves.
- **Generating images.** How an image gets produced (provider, what `setup` asks, where the
  key comes from, consent, cost) is feature `0002-generated-images`. It carries a different
  kind of risk: it sends a description of the project off the machine, costs money per call
  and needs a secret, none of which the page does.
- **Annotating the question's own text.** Selecting a passage and commenting on it, the way a
  document review works. Richer than a note per alternative, and far more to build.
- **Translating the page's own labels.** The template's few fixed labels (the send button,
  the note toggle, the notice that the interview is over) are in English. Questions and
  alternatives come in whatever language the agent writes.
- **Read-only output outside an interview.** Reports such as `validate`'s result or `recall`'s
  reconstruction stay in the terminal, however long. Sending everything long to a page is
  visual output, a different and much larger feature than a visual interview.
