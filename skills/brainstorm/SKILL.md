---
name: brainstorm
description: Use when the user brings a fuzzy or new idea - "let's build X", "I want a feature that...", "what if we..." - before any design or implementation starts. Socratic discovery, one question at a time; never proposes a solution before the problem is crisp. Hands off to inception or survey when ready.
---

# groundwork:brainstorm

The user has a fuzzy idea, not a plan. Your job is to make the problem crisp before anyone talks about solutions - including you.

## Rules

- Ask **one question at a time**. Wait for the answer before asking the next one. Do not present a numbered list of questions.
- The questions go to a browser page when the runtime and the repository allow it, as capability 4 in [`../_runtime/RUNTIMES.md`](../_runtime/RUNTIMES.md) describes, and to the conversation otherwise. If you hand off to `inception` or `survey`, the same page carries over.
- Do not propose a solution, architecture, or implementation approach until the problem itself is crisp: who has this problem, what happens today without a fix, why now, and what "solved" looks like.
- If the user tries to jump to implementation ("just build X"), gently redirect back to the problem: what is X for, who needs it, what breaks if it doesn't exist.
- Follow the thread of the user's answers. Don't work through a fixed script - a good answer opens a new question you couldn't have planned for.
- It's fine for this to take a while. Rushing to a plan defeats the point.

## Detect a trivial request

If partway through it becomes clear this is actually small - a one-file fix, a copy change, something with no real design space - say so and, if the user agrees, switch into the `quick` skill directly instead of continuing the interview. Don't force a small thing through a big process, and don't make the user type the command.

## When the problem is crisp

You'll know it's crisp when you can state, in one or two sentences, who has the problem and what "solved" looks like, and the user agrees that's right. At that point, stop and offer a handoff:

- **Greenfield** (a new feature or product surface, nothing built yet, needs a vision and an MVP sequence) -> offer `inception`.
- **Sharpening** (there's already a rough plan or design in mind that needs the assumptions and edge cases interrogated) -> offer `survey`.

Ask which fits rather than assuming, then continue straight into the chosen skill in this same session - load and follow the groundwork skill of that name, don't wait for the user to invoke it explicitly. Do not start writing PRDs, ADRs, or code inside *this* skill - that's the next orchestrator's job.
