# 0002. Generated images

Opened during the survey of `0001-visual-interview` so the idea is not lost. It records what
was said there and nothing more: this feature has not been surveyed yet.

## Problem

Some options in an interview are better shown as an image than described. The interview page
from feature 0001 can show an image file the agent points to, but nothing produces that
image.

## Users

Whoever answers groundwork's interviews on the page from feature 0001, in a project that has
access to image generation.

## Goals

When the project has access to image generation, the agent uses it to illustrate questions
and alternatives. All three of these uses are wanted:

- **Interface screens.** How a screen would look under each option.
- **Visual direction.** Style, mood, identity: a few paths the product's look could take.
- **Schemes and diagrams.** Architecture, flow, an illustrated concept.

The starting design, stated but not yet interrogated: `setup` asks whether the project wants
to use OpenAI, another model, or an image-generation MCP, and the credential is read from an
environment variable.

## Non-goals

Not discussed yet.

## Acceptance criteria

Not defined yet. `survey` has to settle at least: which providers or MCPs, what `setup` asks,
where the key comes from, consent for sending a description of the project to an outside
service, and cost.

## Out of scope

- **Showing the image.** The page and how it displays an image file belong to feature 0001.
