# 0002. Page content is Markdown, diagrams, and sandboxed agent-written HTML

## Status
Accepted

## Context
The fourth goal of the feature is seeing the real options rather than short labels. Three
levels of expressiveness were considered for what the agent can put on the page:

- **Markdown only**, rendered by one fixed page template shipped with groundwork. Uniform
  typography; text, lists, tables and code blocks; no diagrams.
- **Markdown plus diagrams.** A fenced `mermaid` block becomes a diagram.
- **Markdown, diagrams, and free HTML.** The agent may send its own HTML for a question or an
  alternative, such as a screen mockup or a side-by-side comparison.

Free HTML has three costs. It spends more tokens per question. The look stops being uniform.
And it opens a hole in the one channel that steers the agent: what the agent writes can
contain text that came from the repository or the web, and HTML that runs script inside the
interview page could submit an answer in the person's name.

## Decision
The agent sends Markdown by default, a fenced `mermaid` block renders as a diagram, and the
agent may also send free HTML where it shows an option better than prose does. Agent-written
HTML renders inside an isolated frame that cannot run script and cannot reach the page around
it. The extra token cost is accepted.

## Consequences
- An alternative can be shown as the thing itself: a mockup, a layout, a comparison.
- Questions that use free HTML cost more tokens and may not match the page's typography.
  Markdown stays the default so that most questions stay cheap and uniform.
- The frame's isolation is a security boundary, not a styling choice: nothing the agent sends
  may be able to answer on the person's behalf. It needs a test of its own.
- Mockups are static. Script does not run inside the frame, so an interactive mockup is ruled
  out.
- Where the Markdown renderer and the diagram library come from (a CDN, or shipped with the
  plugin) is still open, and is decided together with the server.
