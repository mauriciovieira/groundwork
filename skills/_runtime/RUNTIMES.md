# Runtime capabilities groundwork relies on

groundwork skills are plain prose. They are meant to be readable and executable by any
coding agent that can load a skill, not only by the runtime they were first written for.

Four capabilities are the only places where a runtime's own primitives matter. Every skill
that needs one describes it in neutral terms and points here. If your runtime does not
provide one, the degraded path below is always correct - slower, never wrong.

## 1. Load a sibling skill

**What groundwork needs:** an orchestrator finishing its stage hands off to the next one
inside the same session, without waiting for the user to invoke it. `brainstorm` hands off
to `survey`, `build` to `validate`, `validate` to `code-review`.

**How to satisfy it:** load the named groundwork skill and follow it. If your runtime cannot
address a skill by name, read the file directly - the skills sit side by side, so from any
skill the sibling is at `../<name>/SKILL.md`, and from the install root at
`skills/<name>/SKILL.md`.

**Degraded path:** none needed. Reading the file always works.

## 2. Dispatch independent workers

**What groundwork needs:** several units of work that share no state, run at the same time,
each in its own context so one worker's findings cannot bias another's.

Three skills use it, and the isolation is the point in all three:

| Skill | Workers | Why they must not share context |
| --- | --- | --- |
| `survey` (map speed) | one `researcher` per research ticket | each answers one question from sources; a shared context lets one ticket's findings contaminate another's |
| `build --parallel` | one `slice-builder` per unblocked AFK slice | slices are independent by construction; sharing a context would serialize them for no reason |
| `code-review` | `standards-reviewer` and `spec-reviewer` | the two axes are deliberately blind to each other, so neither anchors on the other's findings |

**How to satisfy it:** use whatever primitive your runtime has for running a subordinate
agent with its own context - a subagent, a worker, a task, a background session. Give each
worker only the brief for its own unit of work.

**Degraded path:** run the units one after another in the main agent, and **start each one
from a clean reading of its own brief**. Say once that you are running sequentially because
the runtime has no worker primitive. Never skip a unit, and never merge two units into one
pass to save time - for `code-review` in particular, running the two axes sequentially is
acceptable but running them as a single combined review is not: that destroys the isolation
the two axes exist for.

## 3. Isolate a worker's filesystem

**What groundwork needs:** when several workers write code at once, each needs its own
working tree so two slices never write the same file.

**How to satisfy it:** `git worktree` is the mechanism, and the `worktree` skill describes
it. Some runtimes create one per worker automatically; if yours does, let it, and do not
also create one by hand.

**Degraded path:** if worktrees are unavailable, do not run writers in parallel at all. Fall
back to sequential building in the main tree. Parallel writers in one directory corrupt each
other, so this is the one case where the degraded path is mandatory rather than a preference.

## 4. Show an interview on a page

**What groundwork needs:** every sequence of questions shown on a browser page on this
machine, one question at a time, with the answer going back to the agent. On the page a
question can be Markdown with diagrams, a mockup or an image, and the person can add a note
to each alternative as well as free text.

**How to satisfy it:** run shell commands and read what they print. The server and its
commands are one Python file, `interview/interview.py` next to this one (from a skill,
`../_runtime/interview/interview.py`). Every command prints JSON. Exit status 0 is success,
3 means "not yet" (no answer, or no browser), 4 means the server is gone, 5 means the
question already had an answer.

1. **Is the page on?** It is the default. It is off when `docs/groundwork/config.json` has
   `"visual_interview": false`, when the person said "ask me here" in this session, or when
   the session fell back to the conversation (step 4). Otherwise run
   `sh interview/available.sh`: on `unavailable: <reason>`, say the reason in one line and
   use the degraded path.
2. **Open it.** Run `python3 interview.py start`
   from the repository root, whose name the page shows, or `start --dir <dir>` with the
   `dir` an earlier `start` printed in this session, which reuses that server if it is
   alive. It prints `{"dir", "url", "fresh"}`. Open the URL in the person's browser if the
   runtime can, and
   say in one line that the questions are on a page at that URL, and that "ask me here" keeps
   them in the conversation. With a key for images, the same line says that images are
   generated through OpenAI with the named variable and that "no images" turns that off.
3. **Recap.** When `fresh` is true and the work already has decisions, pipe a short Markdown
   summary of them, written from `prd.md`, the ADRs and the glossary, to `recap --dir <dir>`
   before the first question. The page titles it, so give it no heading of its own.
4. **Ask.** Pipe each question as JSON to `post --dir <dir>`:
   `{"skill", "body", "multiple", "options": [{"id", "label"}]}`, with the body in Markdown.
   It prints the question's number `n`. Also write the question in full in the
   conversation: the question, its context and its alternatives. What only a browser can
   show (a diagram, a mockup, an image) is referenced there, not reproduced. After the first
   question, `loaded --dir <dir> -t 30`: exit 3 means no browser loaded the page, so say so,
   show the URL, and ask in the conversation for the rest of the session, until the person
   opens the URL and says "use the page".
   An answer that arrives from the page counts as "use the page": when `answer` exits 5, or
   `wait -t 0` prints an answer from the page, the person is there, so go back to it.
5. **Wait.** `wait --dir <dir> -n <n> -t <seconds>` prints the answer,
   `{"choices", "notes", "text", "source"}`. Wait about 30 minutes in all, in slices if the
   runtime limits how long a command may run, then say in the conversation that you stopped
   waiting. The server keeps the answer: when the person next says anything,
   `wait -t 0` fetches it. A runtime that can run a command in the background and wake the
   agent when it finishes may run one long `wait` that way instead.
6. **An answer in the conversation counts too.** Record it with `answer --dir <dir>`, JSON
   `{"n", "choices", "notes", "text"}` on stdin, so the page's history stays whole. Exit 5
   means the page answered first: it prints the answer that stands; say which one won and
   go on with it.
7. **The server is gone** (exit 4, for instance after an hour with nobody in contact): start a
   new page, post the recap, and ask the pending question again.

The boundary: a sequence of questions goes to the page, and
a single confirmation stays in the conversation. One exception: while a page is open, the closing goes to the page too (the
summary of what changed and the confirmation of the hand-off), and only then
`end --dir <dir>` ends it. Within one session the same page carries across hand-offs between
skills that interview: pass the same `--dir`, and each skill posts under its own name, which
the page marks with a divider. The page ends when the chain reaches a skill that does not
interview, or when the person declines the hand-off.

History on the page is read-only. To change an earlier answer the person says so in the
current one, and the agent reopens that branch the normal way, superseding an ADR where one
applies.

**Degraded path:** the conversation, one question at a time, exactly as `interview-loop`
describes. It is always correct: when the runtime cannot run a shell command, when
`python3` is unavailable, when the page is turned off, or when no browser loads it.

## Mockups and images in an interview

**Agent-written HTML.** A question, and any of its alternatives, may carry `"html"` beside its
Markdown: a mockup of a screen, a layout, or a side-by-side comparison, shown as the thing
itself rather than described. The page shows it only inside a frame with an empty sandbox,
apart from the page. Mockups are static: script, forms and popups do not work there, and
nothing in the frame can reach the page or answer for the person. Inline `<style>` and inline
SVG work. An image inside the HTML must be one registered with `image` or `generate`, referenced
by the relative URL the command printed (`<img src="images/<name>.png">`); a `data:` URL or an
image from another site does not load.

**Screens and logos** are drawn according to `openai_api_key_env` in
`docs/groundwork/config.json` (feature 0002):

- **With a key** (the field names a variable; whether it is set is for `generate` to find out,
  so never read it yourself): a screen is a generated image, and it replaces the HTML mockup
  rather than sitting beside it; a logo suggestion is a generated image too. Pipe a prompt
  that describes it to
  `python3 skills/_runtime/interview/interview.py generate --dir <dir>` (add
  `--size 1024x1536` for a phone screen). It prints `{"url", "path"}`; put the image in the
  question's Markdown as `![what it shows](<url>)`. For an alternative, which has no
  Markdown, give it
  `"html": "<img src=\"<url>\" alt=\"what it shows\" style=\"max-width:100%\">"`;
  the page captions that frame as a generated image, not as a mockup. The command reads the
  key from the variable itself: never pass the key, print it, or put it in a prompt.
- **Without a key** (the field is absent): a screen is a static HTML mockup in the frame
  (`"html"`), and a logo suggestion is SVG the agent writes, inline in that HTML. Nothing
  leaves the machine.
- Diagrams stay `mermaid` blocks with a key or without one. They never go to the image API.

With a key, the one line that announces the page also says that images are generated through
OpenAI with the named variable, and that saying "no images" turns that off for the session.

**When generation fails.** `generate` exits 6 and prints
`{"status": "unavailable", "reason"}` when the call fails or the named variable is empty, and
shows nothing. Say the reason in one line in the conversation and, while a page is open, at the
top of the next question's body too, with how to turn generation back on ("use images"): the
person may be reading only the page. Draw that screen or logo as you would without a key, and
do not call `generate` again for the rest of the session, until the person says
"use images". Saying "no images" turns generation off for the session the same way. Exit 1
means the config names no variable, which is the same as having no key.

**Keeping an image.** Images vanish when the server ends. When the person says to keep one,
copy `path` from what the command printed into `docs/groundwork/features/NNNN-slug/images/`
before the page ends, and link it from the PRD or ADR that records the decision.

To show an image file that already exists, `interview.py image --dir <dir> --file <path>`
registers it and prints its URL and path the same way. The page serves only images
registered like this.

## Distribution

`skills/` is the whole install surface. Nothing inside it refers to a specific runtime's
environment variables or tool names, so the directory can be installed anywhere a runtime
looks for skills. `install.sh` symlinks it into `~/.agents/skills/`, which several agents
read directly.

`agents/` sits outside that surface on purpose. Those files describe subagents in Claude
Code's own format - fields like `model`, `effort` and `maxTurns` have no portable meaning.
Agent names appear in the skills as `groundwork:<name>` - the address Claude Code uses for a
plugin's agents. A runtime that does not namespace agents should read that as the bare name.

A runtime with a different worker format should translate the role described in each file
rather than copy the frontmatter: what the worker is for, what it may not do, and what it
must return are stated in the body of every agent file, which is the portable part.
