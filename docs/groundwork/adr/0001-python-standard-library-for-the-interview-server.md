# 0001. The interview server is one Python file on the standard library

## Status
Accepted

## Context
The visual interview (feature `0001-visual-interview`) needs a small local server and a
command the agent runs to talk to it. Its behaviour was already decided; the implementation
was not. It is the first program in a repository that until now was prose and POSIX sh, with
jq and perl as its only external tools.

Five criteria were fixed before any design existed, most important first:

1. Runs on what every groundwork user already has. No new installation step.
2. The security boundary (loopback only, a per-session secret on every request, only
   registered files served) is easy to get right and to test, with as little hand-written
   HTTP handling as possible.
3. It can be audited: small, one file, no build step.
4. It works the same on macOS and Linux.
5. It works without internet.

Three designs were produced independently and judged blind against them, each criterion
scored 1 to 5:

| Candidate | 1 | 2 | 3 | 4 | 5 | Weighted (5, 4, 3, 2, 1) |
|---|---|---|---|---|---|---|
| One Perl file, core modules only, rendering Markdown and diagrams itself | 4 | 3 | 4 | 4 | 5 | 57 |
| Files as the interface: an sh command, a Perl bridge, a vendored Markdown library | 4 | 4 | 2 | 4 | 2 | 52 |
| One Python file on the standard library, a vendored Markdown library | 2 | 4 | 3 | 3 | 2 | 43 |

The judge ranked them in that order. Read strictly by priority instead of by weight, the
second would lead the first by one point on criterion 2. The Python design is last either
way, because `python3` is a new prerequisite and criterion 1 weighs most.

Each Perl design broke something already decided:

- The single Perl file drew only flowcharts with its own layout code, where feature ADR 0002
  promises that a `mermaid` block renders as a diagram. Its HTTP handling was written by
  hand, in a file of about 700 lines.
- Files as the interface kept questions and answers as files in a session directory. A
  forced kill leaves that transcript on disk, against the PRD's "No second record". That is
  the central idea of the design, not a detail of it.

The Python design broke no decided requirement, and it has the least hand-written HTTP of
the three: a route table on top of the standard library's server.

The maintainer chose the Python design, overruling the judge's ranking.

## Decision
The interview server and the agent's command are one Python 3 file that uses only the
standard library, shipped under `skills/_runtime/`. It needs `python3` 3.8 or newer.

The page is one static HTML file. Markdown is rendered in the browser by a library shipped
with the plugin, with raw HTML inside Markdown switched off. The diagram library is loaded
from a CDN at a pinned version with an integrity check. Without a network connection a
diagram shows as its source and everything else works. This settles the point feature
ADR 0002 left open.

## Consequences
- `python3` is groundwork's first new prerequisite, accepted against criterion 1. It is a
  prerequisite of the page only: where it is missing, the interview happens in the
  conversation, which is the degraded path feature ADR 0001 already requires.
- That departs from one consequence of feature ADR 0001, which said the server's language
  has to be something every groundwork user already has. What holds instead: the page exists
  where `python3` does, and the conversation covers everyone else.
- On macOS `/usr/bin/python3` can be a stub that offers to install the Command Line Tools.
  Finding out whether Python is usable must not raise that prompt in the middle of an
  interview. Settled in build: `skills/_runtime/interview/available.sh`, plain `sh`, asks
  `xcode-select -p` (which never prompts) before it runs a `python3` that is the system
  stub, and does not run that `python3` at all when the answer is no.
- groundwork writes a route table and no HTTP machinery. The standard library's server is
  not hardened, so loopback plus the secret carry the whole boundary, and limits such as
  request body size are added by hand.
- Loading the diagram library from a CDN is an availability and supply-chain dependency,
  accepted against criterion 5 and limited to diagrams.
- Registered images work in Markdown. In the sketch they do not work inside agent-written
  HTML, because the isolated frame does not hold the secret. Build either lifts that limit
  or documents it.
- The tests for the server need `python3`. Where the suite runs without it, the protections
  of feature ADR 0004 go untested, so CI has to have it.
- No browser runs in the test suite. The frame's isolation is checked by reading the page
  source, so a browser bug would pass.
- The README's prerequisites and `detected_stack` in `docs/groundwork/config.json` change
  when the code lands, not before.
- To verify during build, none of it checked yet:
  - whether the vendored minified library passes the punctuation scan in `tests/run.sh`,
    and what to do if it does not;
  - whether the diagram library is a single file, which the integrity check depends on;
  - behaviour on Linux, where no candidate was run;
  - that the server refuses a port another listener holds. On macOS, with the standard
    library's default, it bound one anyway; the sketch turns that default off.
