# 0002. Generated images

Opened during the survey of `0001-visual-interview` so the idea is not lost. The provider and
what `setup` asks were decided afterwards. The rest has not been surveyed yet: see the open
questions under Acceptance criteria.

## Problem

Some options in an interview are better shown as an image than described. The interview page
from feature 0001 can show an image file the agent points to, but nothing produces that
image.

## Users

Whoever answers groundwork's interviews on the page from feature 0001, and whoever sets up a
project that has an OpenAI API key.

## Goals

When the project has an OpenAI key configured, the agent always generates an image for:

- **Interface screens.** A mockup or wireframe of how a screen would look under each option.
- **Logo suggestions.**

During the survey of feature 0001 the person also wanted visual direction (style, mood,
identity) and schemes and diagrams. Diagrams stay as Mermaid, key or not. Visual direction
beyond logos was not mentioned when the provider was chosen.

## Non-goals

- **Other providers and image-generation MCPs.** OpenAI is the only provider for now.

## Acceptance criteria

- `setup` asks for the name of the environment variable that holds the OpenAI API key (for
  example `OPENAI_API_KEY`), or lets the person say there is none. (ADR 0001)
- When it asks, `setup` says in one sentence what will leave the machine and where: a
  description of each screen or logo, sent to OpenAI. Answering with a variable name is the
  consent, once per repository, and removing the key from the config withdraws it. Nothing
  asks again per session or per image. (ADR 0001)
- With a key, the one line that announces the page (feature 0001) also says that images are
  generated through OpenAI with the named variable. Saying "no images" turns generation off
  for the rest of that session, and screens and logos are drawn as they are without a key.
  This is a notice, not a question: it protects whoever cloned the repository with the
  variable already set. (ADR 0001)
- groundwork sets no cost limit of its own. The sentence `setup` says when it asks for the
  variable also says that each image is a paid call, and any spending limit lives in the
  OpenAI account. (ADR 0001)
- When a call fails, or the named variable is empty in the session, the agent says why in one
  line and draws that screen or logo as it does without a key. It does not call again for the
  rest of the session, since an exhausted quota or an empty variable would fail every time;
  saying "use images" switches generation back on. (ADR 0001)
- Generated images live with the interview's server and are gone when it stops, like the
  rest of the interview. When the person says to keep one, the agent copies it into
  `docs/groundwork/features/NNNN-slug/images/` and the PRD or ADR that records the decision
  links to it. Only what was chosen enters the repository. (ADR 0001)
- `docs/groundwork/config.json` stores the variable's name, never its value, as
  `"openai_api_key_env": "OPENAI_API_KEY"`. An absent key means there is none. (ADR 0001)
- With a key configured, the agent always generates an image for an interface screen and for
  logo suggestions, through OpenAI's image API, and shows it on the page as an image file,
  the way feature 0001 shows any image. (ADR 0001)
- With a key, the generated image replaces the agent-written HTML mockup for a screen. Each
  alternative shows one picture of the screen, not two. (ADR 0001)
- Without a key, nothing is sent to OpenAI. The agent draws with what feature 0001's page
  already renders: a screen as a static mockup in agent-written HTML, and a logo suggestion as
  SVG the agent writes, both inside the isolated frame. (ADR 0001)
- Diagrams are never sent to the image API. With a key or without one, a diagram is a
  `mermaid` block, which is exact, costs nothing, sends nothing off the machine, and can be
  copied as text into a PRD or an ADR. (ADR 0001)

Still open, to settle before this feature goes to `to-issues`:

- Who makes the call. Feature 0001 requires that the agent's side be a shell command that
  names no runtime.

## Out of scope

- **Showing the image.** The page and how it displays an image file belong to feature 0001.
