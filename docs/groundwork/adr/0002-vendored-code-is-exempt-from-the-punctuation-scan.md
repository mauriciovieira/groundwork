# 0002. Vendored third-party code is exempt from the punctuation scan

## Status
Accepted

## Context
`tests/run.sh` scans every tracked text file for a list of punctuation glyphs that mark
machine-written prose, and fails on any of them. Project ADR 0001 ships a third-party
Markdown library, minified, inside the repository. Such a file may well contain those
glyphs. Whether it does was not checked.

Three ways out were considered:

- **Exempt one directory.** Third-party code sits in a single place and the scan skips it.
- **Do not ship it.** Load the Markdown library from a CDN, as the diagram library already
  is. The repository stays clean, but without a network connection the page shows raw
  Markdown.
- **Render Markdown on the server**, in Python written for groundwork. No third-party code
  and it works offline, at the price of a hand-written renderer to maintain.

Editing the vendored file until it passes was not an option: a changed copy can no longer be
compared with what its authors published.

## Decision
Third-party code shipped with the plugin lives in one `vendor/` directory, byte-identical to
its upstream release at a pinned version. The punctuation scan skips that directory and
nothing else.

## Consequences
- The scan keeps its meaning. It is about prose this project writes, and third-party code is
  not that.
- The exemption is a path. Anything placed in `vendor/` escapes the scan, so review has to
  keep groundwork's own files out of it.
- The pinned version and where it came from are recorded next to the file. Without them
  "byte-identical" cannot be checked.
- Only the punctuation scan is relaxed. The suite's other checks over tracked files still
  read that directory.
