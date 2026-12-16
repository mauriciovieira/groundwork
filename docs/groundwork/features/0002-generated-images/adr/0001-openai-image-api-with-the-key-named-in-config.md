# 0001. Images come from OpenAI's image API, with the key named in the project config

## Status
Accepted

## Context
Feature 0001's interview page can show an image file, but nothing produces one. The starting
design was that `setup` asks whether the project wants OpenAI, another model, or an
image-generation MCP, and that the credential comes from an environment variable.

Research done in another session on 2026-12-15, and not checked again here, found:

- OpenAI's image API returns raster images, PNG by default. An SVG output exists on some
  models, behind access granted per project, generated in two steps and charged separately.
- For logos drawn natively as vectors, other services exist (Recraft V4 Vector, through
  several hosts, and QuiverAI Arrow).

The person also holds Anthropic and Groq credentials. Whether either offers image generation
was not checked.

The person narrowed the choice to OpenAI.

For diagrams, two answers were weighed. Generating them through the API gives a richer look,
but each one is a paid call, its labels can come out wrong, and the result is a picture
rather than text the Markdown record can hold. Keeping them as Mermaid gives an exact
diagram, at no cost, that sends nothing off the machine.

Without a key, Mermaid draws neither a screen nor a logo. Three answers were weighed: the
agent draws both with what the page already renders, screens only with no logo suggestions,
or text only.

With a key, three answers were weighed for screens: the generated image always replaces the
HTML mockup; both side by side, the HTML carrying exact labels the image may get wrong, at
more tokens and time per question; or HTML by default with an image only when the look
matters, which leaves that call to the agent and goes against "always".

For consent, three answers were weighed: the answer given to `setup`, once per repository;
a confirmation once per session, safer where several people share a repository but one more
question every time; or a confirmation per image, which goes against "always".

The config is committed, so its answer reaches whoever clones the repository with the
variable already set. Three answers were weighed: a notice in the line that announces the
page, with a way to turn images off for the session; accepting it as is; or keeping the
variable's name in a local file outside version control, which is per person but goes
against keeping the name in the project's config.

For cost, three answers were weighed: no limit in groundwork, leaving it to the OpenAI
account; a cap on images per session in the config; or an estimated cost shown before each
generation, which depends on a price list groundwork would have to keep current.

For a failed call, three answers were weighed: draw as without a key for the rest of the
session; draw as without a key for that question only and call again on the next, which
repeats the wait when the quota is gone; or stop and ask, which interrupts the interview for
one image.

For what happens to generated images, three answers were weighed: they vanish with the
interview unless the person says to keep one; every one is kept in the feature's directory,
which piles binary files into the repository and becomes the second record feature 0001
rules out; or every one vanishes and the person saves a logo from the browser by hand.

For who makes the call, three answers were weighed: a command of the Python file that
already serves the page; the agent calling with `curl`, which puts the key on a command line
where the process list shows it and leaves decoding the image to tools that differ between
macOS and Linux; or an image-generation MCP or a runtime's own tool, against feature 0001's
rule that nothing depends on a runtime.

## Decision
The agent generates images through OpenAI's image API.

With a key, the agent always generates an image for an interface screen (a mockup or
wireframe) and for logo suggestions, and for a screen the image replaces the HTML mockup
instead of sitting beside it. Without a key, nothing is sent: the agent draws a screen
as a static mockup in its own HTML and a logo suggestion as SVG it writes, both inside the
isolated frame from feature 0001.

Diagrams are never generated through the API. With a key or without one they stay as
`mermaid` blocks, so feature 0001's diagram decisions hold unchanged.

`setup` proposes `OPENAI_API_KEY` when that variable is set, so the person only confirms, and
otherwise asks for the name of the variable that holds the key, or lets the person say there
is none. The project config stores that name and never the value. When it asks,
`setup` says in one sentence what will leave the machine and where, and answering with a
name is the consent for that repository. Removing the key from the config withdraws it.
Every session that will generate images says so in the line that announces the page, naming
OpenAI and the variable, and "no images" turns generation off for that session.

groundwork sets no cost limit. `setup`'s sentence says that each image is a paid call, and a
spending limit, if wanted, is set in the OpenAI account.

When a call fails, or the named variable is empty, the agent says why in one line, draws as
it does without a key, and stops calling for the rest of the session. "use images" switches
generation back on, the same pattern feature 0001 uses when no browser loads the page.

Generated images vanish with the interview's server. When the person says to keep one, the
agent copies it into `docs/groundwork/features/NNNN-slug/images/`, and the PRD or ADR that
records the decision links to it.

The call is a command of the same Python file that serves feature 0001's page (project ADR
0001), on the standard library. It reads the key from the named variable inside its own
process and registers the resulting image with the page.

## Consequences
- No prerequisite is added: images only appear on the page, and the page already needs
  `python3`.
- The key never appears on a command line, in the process list or in the conversation.
- The Python file now makes an outbound HTTPS request. Its tests cannot call OpenAI, so they
  exercise the command against a stand-in for the API.
- No secret enters the repository. The session that runs the interview must have the named
  variable set.
- With a key, every screen or logo question is a paid call that sends a description of the
  project to OpenAI. Four screen alternatives are four calls.
- Nothing in groundwork stops spending. Whether the OpenAI account's budget blocks calls or
  only alerts was not checked; if it only alerts, nothing stops spending at all.
- Consent belongs to the repository, not to the person. Whoever clones a repository whose
  config names a variable, and has that variable set, is told by the opening line rather
  than asked, and can turn images off for the session before the first one is generated.
- Generating takes time the person waits through, once per alternative shown as an image.
- With a key, the exact text on a screen (labels, field names) is only as right as the image
  model draws it. There is no HTML beside it to check against.
- A passing network failure costs the rest of the session's images unless the person says
  "use images". That is accepted in exchange for never repeating a failure that will not
  clear by itself.
- A kept image is a binary file in the repository. Only chosen ones are kept, so the
  repository grows by what was decided, not by every alternative shown.
- An image the person did not ask to keep is gone once the server stops, even if they wanted
  it later.
- A raster logo is a suggestion, not a finished asset: a chosen one would still need drawing
  as a vector.
- Without a key, nothing new is built: the frame already exists. A logo the agent draws by
  hand will look plainer than a generated one.
- That a static SVG displays inside the isolated frame, which runs no script, is checked
  during build. Nobody has tried it yet.
- Adding another provider is a new decision.
- Model names, endpoints and output formats are checked against OpenAI's documentation during
  build, not taken from the research above:
  - https://developers.openai.com/api/docs/guides/image-generation.md
  - https://developers.openai.com/api/reference/resources/images/methods/generate
