---
name: setup
description: Groundwork configuration for this repository - issue tracker, docs location, triage labels, rules file, the interview page and generated images. Optional - every other skill bootstraps defaults on first use; run this to customize or reconfigure them.
disable-model-invocation: true
---

# groundwork:setup

Configure groundwork for this repository. The output is `docs/groundwork/config.json`. Every other groundwork orchestrator reads that file instead of interviewing the user again. Running this skill is optional: any skill that finds no config bootstraps one with detected defaults (see "Lazy bootstrap" below) - this interview exists to customize or correct those defaults, not to gate the rest of groundwork.

## Lazy bootstrap (used by every other skill)

When any groundwork skill finds no `docs/groundwork/config.json`, it bootstraps one instead of stopping:

1. Detect the tracker: `github` if the repo has a GitHub remote and `gh auth status` succeeds, otherwise `local`. Never assume `linear` - it needs details only the user can give.
2. Detect implementation status using the same signal heuristics step 2 below describes (strong vs supporting signals), but non-interactively: a strong signal present -> `project_type: "existing"` plus a `detected_stack` of what was actually found; otherwise `"greenfield"`, no stack. Skip step 2's show-and-correct loop - the bootstrap records what it detects and moves on; corrections happen through an explicit `setup` run.
3. Take every other default: `docs_dir` `docs/groundwork`, `triage_labels` `[]`, `triage_role_labels` `{}`, `rules_file` `claude`.
4. Write `config.json` in the shape step 4 defines, and seed `glossary.md` per step 5. Skip the rules file - that's an explicit-setup nicety, not a bootstrap need.
5. Tell the user in one line what was assumed, and that `setup` changes any of it. Then continue with the original task - don't derail into this interview.

## 1. Check for an existing config

Look for `docs/groundwork/config.json` (or the configured `docs_dir` if you already know it moved). If it exists:

- Show the user the current settings.
- If `project_type` is missing, or it's `"existing"` with `detected_stack` missing or empty, that's an incomplete or backfill-needed state either way - don't just confirm and stop. Tell the user what's missing, then run step 2 below to detect it and step 4 to write it back into the existing config, leaving every other field untouched. This backfill doesn't need the full reconfigure interview.
- Otherwise, ask whether they want to reconfigure, and if so, which fields (tracker, docs location, triage labels, rules file, the interview page, generated images). Do not re-run the full interview blind.
- If they just want to confirm it's already set up and `project_type`/`detected_stack` are consistent, say so and stop.

If it does not exist, continue.

## 2. Detect implementation status

Inspect the repository for signs of an existing implementation. Weigh signals by strength - a Dockerfile or CI config alone can exist in an otherwise-empty scaffold (this plugin's own repo has both), so don't let those count on their own:

- **Strong signals** (any one of these is enough by itself): a package manifest (`package.json`, `pyproject.toml`, `go.mod`, `Gemfile`, `pom.xml`, etc.), a lockfile, or a real source directory with actual application code beyond scaffolding.
- **Supporting signals only** (never sufficient alone, but corroborate a strong signal): a Dockerfile, CI config, framework-specific config files with no accompanying source.

- **Existing implementation**: at least one strong signal is present. Record what you actually found - language, framework/runtime, package manager, notable infra config - as plain observed facts. Do not infer or invent anything not visible in the repo, and do not fill gaps with a best guess.
- **Greenfield**: no strong signal (empty, docs-only, or just scaffolding - even if a Dockerfile or CI config exists, like this plugin's own repo). Record that plainly. No stack exists yet and none should be decided here - choosing one is `survey`'s job, once a feature is being interrogated, not `setup`'s.

Show the user what was detected (or that nothing was found) and let them correct it before writing config. Either way, `setup` only records what's true today - it never makes or implies an architectural decision.

## 3. Ask, one topic at a time

Ask about each of these in turn. Do not batch them into a single wall-of-text question; this is a one-time setup, not a full survey, but each choice deserves its own moment. They are a sequence of questions, so they go to a browser page when the runtime allows it, as capability 4 in [`../_runtime/RUNTIMES.md`](../_runtime/RUNTIMES.md) describes; with no config yet, the page is on unless the person says "ask me here".

**Issue tracker.** Where should `to-issues` create work items?
- `github`: uses `gh issue create`. Check `gh auth status` and that the current directory is inside a repo with a GitHub remote; tell the user plainly if either check fails, rather than silently falling back.
- `linear`: uses the Linear MCP tools if connected, otherwise the user provides team/workspace details as plain config (never store API keys or secrets in `config.json` - if a key is needed, tell the user to set it up via their own Linear MCP connection or environment, and only record the team/workspace identifier here).
- `local`: no external tracker. Work items are appended to each feature's `tasks.md`.

**Docs location.** Default `docs/groundwork/`. Accept an override, but keep it a single directory - the whole layout in this skill assumes one root.

**Triage labels.** Optional. Only meaningful for `github`/`linear`. A short list of labels `to-issues` applies to every issue it creates (e.g. `groundwork`) - pick something that doesn't collide with whatever label string `triage` ends up using for any of its five state roles (their canonical names by default, or this repo's own mapping if you set one via `triage_role_labels` below), or its issues will be indistinguishable from ones still awaiting triage. Skip for `local`.

**Triage role labels.** Optional, and a separate thing from the list above - only ask if the user says they'll use `triage`, and only meaningful for `github`/`linear` (skip for `local`, same as the config above). `triage` moves an issue through five canonical *state* roles (`needs-triage`, `needs-info`, `ready-for-agent`, `ready-for-human`, `wontfix`) and needs to know the actual label string for each one - `triage_role_labels` covers only these five; the `bug`/`enhancement` *category* roles are fixed and not configurable here. Default: each state role's label equals its name. Ask if any should map to a different existing label in this repo's tracker (e.g. role `needs-triage` -> label `bug:triage`); only record the ones that differ.

**Rules file.** Where repo-level rules live:
- `claude` (default): groundwork writes `CLAUDE.md` at the repo root. Right choice for a Claude-only repo.
- `agents`: for a multi-tool repo (Cursor, Codex, Copilot, etc. also read this repo). groundwork writes `AGENTS.md` as the portable source of truth, plus a thin `CLAUDE.md` whose body is `@AGENTS.md` and nothing else except any Claude-specific overrides. Never duplicate rule content across the two files - if a rule applies to every tool, it lives only in `AGENTS.md`.

**Generated images.** Whether the interview page may show screens and logos as images generated through OpenAI. First check whether `OPENAI_API_KEY` is set and not empty in the environment, without printing or reading out its value.
- Set: propose it, so the person only confirms. Ask in one sentence: "Use `OPENAI_API_KEY` to generate interview images through OpenAI? Each screen or logo shown as an image sends a short description of it to OpenAI, and each image is a paid call." Yes records that name; no records nothing.
- Not set: say the same sentence about what leaves the machine and the cost, and ask for the name of the variable that holds the key, or "none".

Answering with a name is the consent for this repository; nothing asks again per session or per image. Record only the variable's name as `openai_api_key_env`, never its value, and leave the field out when there is none. groundwork sets no spending limit: if one is wanted, it is set in the OpenAI account.

## 4. Write the config

If `docs/groundwork/config.json` doesn't exist yet, create the docs directory and write it fresh with every field below that applies: leave out `openai_api_key_env` unless the person named a variable. If it already exists (a reconfigure, or the backfill from step 1), **update it in place**: merge only the fields that changed - the ones the user just answered, or `project_type`/`detected_stack` on a backfill - and leave every other existing field exactly as it was. Never regenerate the whole file from this template over an existing config; that's how a backfill run would silently clobber someone's `tracker`, `docs_dir`, `triage_labels`, or `rules_file`.

Full shape of the file:

```json
{
  "version": 1,
  "tracker": "github",
  "docs_dir": "docs/groundwork",
  "triage_labels": [],
  "triage_role_labels": {},
  "rules_file": "claude",
  "visual_interview": true,
  "openai_api_key_env": "OPENAI_API_KEY",
  "project_type": "existing",
  "detected_stack": {
    "language": "...",
    "framework": "...",
    "package_manager": "...",
    "notes": "..."
  }
}
```

Adjust fields to what was chosen. For `tracker: "github"`, you may add a `"github": {"repo": "owner/name"}` block detected from the remote. For `tracker: "linear"`, add `"linear": {"team": "..."}` if the user gave one. `triage_role_labels` only needs entries for roles whose label differs from its own name - leave it `{}` if none do. `visual_interview` is `true` unless the person wants interviews to stay in the conversation; an absent key also means on. `openai_api_key_env` is present only when the person consented to generated images; it holds a variable's name, never a key. Never write secrets into this file.

One more optional block, `verify`, records where this repository's verification CLI and its evidence directory live, with both paths relative to `docs_dir`:

```json
"verify": { "cli": "verify/control", "evidence_dir": "verify/evidence" }
```

A second optional block, `judges`, names the tier the judging workers run on:

```json
"judges": { "model": "opus" }
```

The point is that a judge must not run on the same tier as the work it judges - a reviewer and its arbiter at the same tier is the arrangement the arbiter exists to break. Ask for it only if the user brings it up; where it is absent, the judge agents' own default applies.

Do not write the `verify` block here. The `verify` skill writes it when `verify --init` builds the CLI, because the paths are only true once that exists. Its absence is the signal that this repository has no verification yet: `build` and `validate` say so once and carry on rather than blocking.

Set `project_type` to `"existing"` or `"greenfield"` per step 2. Only include `detected_stack` for `"existing"` - populate it with what was actually found, nothing invented. For `"greenfield"`, omit `detected_stack` entirely (or leave it `null`); the stack gets decided later, in `survey`, and recorded as ADRs, not here.

## 5. Seed the docs

If it doesn't already exist, create `docs/groundwork/glossary.md` from the `templates/glossary.md` file bundled with this skill.

Leave it mostly empty; other skills fill it in as work happens. Do not translate or rewrite the template headers - later skills add content in whatever language the conversation is in, not a language baked in here.

## 6. Write the rules file

- `rules_file: "claude"`: if `CLAUDE.md` already exists at the repo root, leave its content alone and just confirm it's there. If it doesn't exist, create a minimal one that documents that this repo uses groundwork and points at `docs/groundwork/`.
- `rules_file: "agents"`: create `AGENTS.md` at the repo root if it doesn't exist (minimal, same content as above). Create or update `CLAUDE.md` so its body is exactly `@AGENTS.md` plus, only if needed, a short "Claude-specific" section below it. If `CLAUDE.md` already has unrelated content, ask before overwriting it rather than clobbering the user's existing rules.

## 7. Confirm and hand off

Tell the user what was created. Suggest a next step based on where they are:
- Have an idea but no plan yet -> `brainstorm`
- Already talked through a plan in this conversation -> `to-prd`
- Have inbound issues already sitting in the tracker -> `triage`
- Just want setup done for now -> stop here.

Never re-run this interview automatically. When another groundwork skill can't find `docs/groundwork/config.json`, it follows the Lazy bootstrap above rather than running this interview or asking the same questions inline.
