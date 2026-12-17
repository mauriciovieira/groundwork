# Changelog

All notable changes to this project are documented in this file.

## [2.5.1] - 2026-12-17

### Fixed

- release on the push that merges a pull request ([#37](https://github.com/mauriciovieira/groundwork/pull/37))

## [2.5.0] - 2026-12-17

### Added

- ask one question on a local page and get the answer ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- check python3 is usable without an installer prompt ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- render questions as Markdown, with mermaid diagrams ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- show image files on the page and generate them ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- offer generated images, proposing OPENAI_API_KEY ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- keep history, skill dividers and a recap on the page ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- record an answer typed in the conversation ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- know a browser loaded the page, and end when idle ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- interviews now open on a browser page by default ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- carry agent HTML with a question and its alternatives ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- show agent HTML only in a frame with an empty sandbox ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- exit 6 with a reason when image generation is unavailable ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- print the path of the image file the commands wrote ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- tell agents how to show mockups, logos and kept images ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- show which repository the interview is about ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- label mockups and generated images on the page ([#36](https://github.com/mauriciovieira/groundwork/pull/36))

### Fixed

- say plainly when more than one alternative may be chosen ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- offer the interview page and generated images when reconfiguring ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- tell the person on the page when images are off and how to resume ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- treat an answer given on the page as going back to it ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- keep the image key on loopback and off redirects ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- treat a stale or ended server as gone, not as a crash ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- caption generated images in frames and keep a tab checking in ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- leave the key check to generate and show images in alternatives ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- tell agents to start the server from the repository root ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- write the image key's variable only when the person named one ([#36](https://github.com/mauriciovieira/groundwork/pull/36))

### Changed

- open PRD for the visual interview feature ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- decide visual interview is a host-neutral capability ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- rewrite visual interview PRD and ADR in English ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- scope the visual interview to sequences of questions ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- send an interview's closing to its open page ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- keep one interview page across skill hand-offs ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- rebuild a restarted interview page from the record ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- make the interview page the default with an off switch ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- fall back to the conversation when no page checks in ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- define what an answer on the interview page holds ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- keep interview history read-only ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- allow sandboxed agent-written HTML on the page ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- split image generation into its own feature ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- accept answers from the conversation while the page waits ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- mirror every interview question in the conversation ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- prefer port 33333 and fall through to the next free ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- bind the interview server to loopback behind a secret ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- bound how long the agent waits for an answer ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- let the interview server end itself when left alone ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- fix the page typography in numbers ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- choose Python for the interview server ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- add glossary and the criteria repo conventions imply ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- exempt vendored code from the scan and close the PRD ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- generate images through OpenAI, key named in config ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- keep diagrams as Mermaid even with an image key ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- draw screens and logos in the frame when there is no key ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- let the generated image replace the HTML mockup ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- take consent once per repository in setup ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- announce image generation and allow turning it off ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- leave the image spending limit to the OpenAI account ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- fall back for the session when image generation fails ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- keep only the generated images the person chooses ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- make the image call a command of the interview server ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- require python3 and curl so the interview tests cannot skip ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- map the visual interview and drive it from the install ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- name the punctuation scan so it can run on any files ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- record how the python3 check avoids the macOS installer prompt ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- vendor markdown-it 15.1.0 outside the glyph scan ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- record what building Markdown and diagrams settled ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- let setup propose OPENAI_API_KEY so the person only confirms ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- map generated images ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- ship the licenses of the libraries markdown-it bundles ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- describe the page's history, dividers and recap ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- describe answers from the conversation and the wait statuses ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- describe the loaded check and the idle limit ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- describe agent HTML in a sandboxed frame ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- describe the unavailable status of generate ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- describe the path printed for an image ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- record that the background wake-up path was verified ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- say the skills now interview on the page and draw logos ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- assert the rest of capability 4's instructions ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- add what the second verification round showed the page lacks ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- describe the page's labels, its repository name and the way back ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- wrap the lines that ran past the rest ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- say why two vendored licenses share a checksum ([#36](https://github.com/mauriciovieira/groundwork/pull/36))
- record Python and the page's prerequisite in the detected stack ([#36](https://github.com/mauriciovieira/groundwork/pull/36))

## [2.4.0] - 2026-09-10

### Added

- verify the foundation and commit one transformation at a time ([#21](https://github.com/mauriciovieira/groundwork/pull/21))

## [2.3.2] - 2026-09-10

### Changed

- draw the flow and document the proof loop ([#20](https://github.com/mauriciovieira/groundwork/pull/20))

## [2.3.1] - 2026-09-10

### Changed

- verify groundwork with its own verification skill ([#19](https://github.com/mauriciovieira/groundwork/pull/19))
- record the verify config and keep evidence out of git ([#19](https://github.com/mauriciovieira/groundwork/pull/19))

## [2.3.0] - 2026-09-10

### Added

- add why, how and recall ([#18](https://github.com/mauriciovieira/groundwork/pull/18))

### Fixed

- catch Portuguese as it is actually written, and check every tracked file ([#18](https://github.com/mauriciovieira/groundwork/pull/18))
- close the gaps both review axes found ([#18](https://github.com/mauriciovieira/groundwork/pull/18))
- refuse to certify a feature nothing can demonstrate ([#18](https://github.com/mauriciovieira/groundwork/pull/18))

### Changed

- drop the Portuguese language gate ([#18](https://github.com/mauriciovieira/groundwork/pull/18))
- restore the credit assertions dropped with the language gate ([#18](https://github.com/mauriciovieira/groundwork/pull/18))

## [2.2.0] - 2026-09-10

### Added

- stop letting the author of a thing be its judge ([#17](https://github.com/mauriciovieira/groundwork/pull/17))

## [2.1.0] - 2026-09-10

### Added

- prove a feature works instead of asserting it ([#16](https://github.com/mauriciovieira/groundwork/pull/16))
- require proof before a slice or a feature counts as done ([#16](https://github.com/mauriciovieira/groundwork/pull/16))

### Fixed

- stop the language check from matching its own word list ([#16](https://github.com/mauriciovieira/groundwork/pull/16))

### Changed

- add structural tests and run them in CI ([#16](https://github.com/mauriciovieira/groundwork/pull/16))
- match the not-implemented die, not any die ([#16](https://github.com/mauriciovieira/groundwork/pull/16))

## [2.0.0] - 2026-09-10

### Added

- run on any agent that can load a skill ([#13](https://github.com/mauriciovieira/groundwork/pull/13))

### Fixed

- keep the Codex manifest version in step with the Claude ones ([#13](https://github.com/mauriciovieira/groundwork/pull/13))

### Changed

- drop runtime-specific references from skill prose ([#13](https://github.com/mauriciovieira/groundwork/pull/13))
- cover multi-runtime install and credit prior art ([#13](https://github.com/mauriciovieira/groundwork/pull/13))

## [1.0.0] - 2026-08-10

### Added

- auto-invoke advisory skills, chain orchestrators, lazy-bootstrap config ([#12](https://github.com/mauriciovieira/groundwork/pull/12))

### Fixed

- hand-offs into flagged skills read the SKILL.md directly ([#12](https://github.com/mauriciovieira/groundwork/pull/12))
- make lazy bootstrap detection explicitly non-interactive ([#12](https://github.com/mauriciovieira/groundwork/pull/12))

## [0.3.0] - 2026-07-16

### Added

- fold wayfinder's map/ticket planning into survey ([#11](https://github.com/mauriciovieira/groundwork/pull/11))

### Fixed

- apply Copilot round-1 feedback ([#11](https://github.com/mauriciovieira/groundwork/pull/11))
- apply Copilot round-2 feedback, move attribution to NOTICE ([#11](https://github.com/mauriciovieira/groundwork/pull/11))
- apply Copilot round-3 feedback ([#11](https://github.com/mauriciovieira/groundwork/pull/11))
- apply Copilot round-4 feedback ([#11](https://github.com/mauriciovieira/groundwork/pull/11))
- apply Copilot round-5 feedback ([#11](https://github.com/mauriciovieira/groundwork/pull/11))
- apply Copilot round-6 feedback ([#11](https://github.com/mauriciovieira/groundwork/pull/11))

### Changed

- credit mattpocock's wayfinder skill in the README ([#11](https://github.com/mauriciovieira/groundwork/pull/11))
- credit mattpocock/skills and igoruehara/spec-driven in LICENSE ([#11](https://github.com/mauriciovieira/groundwork/pull/11))

## [0.2.6] - 2026-07-11

### Changed

- remove the handoff skill and STATE.md ([#10](https://github.com/mauriciovieira/groundwork/pull/10))

## [0.2.5] - 2026-07-11

### Fixed

- scope changelog to the PR's own commits via the API ([#9](https://github.com/mauriciovieira/groundwork/pull/9))
- grant pull-requests:read, drop merge commits from PR history ([#9](https://github.com/mauriciovieira/groundwork/pull/9))

## [0.2.4] - 2026-07-11

### Added

- let a bump:minor/bump:major label override the release type ([#8](https://github.com/mauriciovieira/groundwork/pull/8))

## [0.2.3] - 2026-07-11

### Fixed

- dedupe squash-merge PR number, link PR refs in changelog ([#7](https://github.com/mauriciovieira/groundwork/pull/7))

## [0.2.2] - 2026-07-11

### Fixed

- stop dropping the last commit line in changelog generation ([#6](https://github.com/mauriciovieira/groundwork/pull/6))

## [0.2.1] - 2026-07-11

### Changed

- add automated patch release workflow and changelog ([#5](https://github.com/mauriciovieira/groundwork/pull/5))

## [0.2.0] - 2026-07-10

### Added

- add triage and improve-codebase-architecture skills ([#1](https://github.com/mauriciovieira/groundwork/pull/1))
- gate issue generation on a settled implementation stack ([#3](https://github.com/mauriciovieira/groundwork/pull/3))

### Changed

- rename grill to survey, grilling to interview-loop ([#2](https://github.com/mauriciovieira/groundwork/pull/2))
- bump plugin version to 0.2.0 ([#4](https://github.com/mauriciovieira/groundwork/pull/4))

## [0.1.0] - 2026-07-09

### Added

- scaffold groundwork spec-driven-development plugin
