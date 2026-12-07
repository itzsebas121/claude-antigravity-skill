# claude-antigravity-skill

**Claude orchestrates, Google Antigravity models write the code.**

[Leer en español](README.es.md)

![Demo: Claude delegates a task to Gemini and gets a one-line verified report](docs/demo.gif)

## Quick install

In Claude Code:

```
/plugin install antigravity --marketplace itzsebas121/claude-antigravity-skill
```

See [Install](#install) for older Claude Code versions, the script installer, and Windows requirements.

## How to use it in Claude Code

**Just ask, no model names (automatic delegation):**

> Add email validation to the signup form, with tests.

Claude chooses the executor (for example, Gemini 4 Neon with `-Kind code`), tells you who it delegated to in one line, writes the brief, re-runs your tests, and reviews the diff.

**Name a model:**

> Use Gemini Carbon to split src/cart.js into modules.

Claude delegates to Gemini Carbon (`-Model` or `-Kind refactor`) and reviews the diff when it finishes.

**Second opinion:**

> Ask Gemini to review my diff.

Claude runs `-Kind review` with `-Context "git diff"` in read-only mode so Gemini inspects the diff without modifying any files.

**Research:**

> Have Hydrogen find out how the Stripe API paginates invoices.

Claude delegates to Gemini Hydrogen with `-Kind research` in read-only mode and returns a short summary without editing your workspace.

**Parallel work:**

> Hydrogen writes tests for src/utils/ while Neon fixes the cart bug.

Claude runs both delegations in parallel on separate files, then verifies each result and reviews the changes.

**Fix-up round:**

When `-Verify` fails (exit 10), Claude automatically sends the failure back to the same conversation with `-Continue` (up to 2 rounds) and re-runs verification, or fixes it directly.

**Opt out for one task, or pause everywhere:**

> Do this one yourself, don't delegate.

Claude handles that task itself without calling Antigravity; to pause automatic delegation across sessions, run `agy-delegate.ps1 -Set auto=off` (and `-Set auto=on` to re-enable it).

**Check models and quota:**

> Which Antigravity models and quota do I have?

Claude runs `agy-delegate.ps1 -Models` (0 tokens of Antigravity quota) and shows your models by family, remaining quota, and which model each `-Kind` picks.

**Stats:**

> How have the delegations gone this week?

Claude runs `agy-delegate.ps1 -Stats` and shows success rate, average seconds, and average tokens per model.

**Report level:**

> From now on use one-line reports.

Claude runs `agy-delegate.ps1 -Set report=line` to save one-line reports as the default for future delegations.

### What it looks like

Illustrative session (the `ANTIGRAVITY` line is real output):

```text
> Add an add(a, b) helper with node:test tests

● Delegating to Antigravity · Gemini 4 Hydrogen (quick)
  ANTIGRAVITY OK · gemini-4-hydrogen-medium · 22s · 26402 tok · Files: add.js, add.test.js · verify OK

● Done. Hydrogen created add.js and add.test.js; I re-ran node --test myself (2/2 pass) and reviewed the diff.
```

## How it works

A [Claude Code](https://code.claude.com) skill that delegates work to any Google Antigravity model (Gemini 4 Neon, Carbon, Hydrogen, Orchestrator, or Claude through Antigravity) using the official `agy` CLI, and returns a **short, verified report**.

**It combines the best of 24 community projects** into one PowerShell script: each idea reimplemented and tested on Windows (see [credits](ACKNOWLEDGEMENTS.md)).

```
You ──► Claude Code (orchestrator)
          │  writes the brief, picks the task kind
          ▼
     agy-delegate.ps1 ── checks quota ── picks model ── scoped permissions
          │
          ▼
       agy -p ──► Gemini 4 Hydrogen / Neon / Carbon / Orchestrator
          │         edits, runs only allowed commands, returns JSON report
          ▼
     agy-delegate.ps1 ── compares with real changes ── re-runs your tests
          │
          ▼
     Claude receives ~10 lines: verdict, summary, files, warnings ──► reports to you
```

## What makes it different

| | |
|---|---|
| **Saves Claude's tokens** | The model returns a forced JSON report (`--json-schema`); Claude receives about 10 lines instead of the full answer. Short `SKILL.md`, with reference files loaded only when needed. |
| **Does not trust the model's "done"** | Compares the files it claims to have changed with the actual changes on disk, warns if existing tests were touched, and re-runs your `-Verify` command itself. |
| **Scoped permissions, no `--dangerously-skip-permissions`** | Per call: regex of allowed commands with no chaining (`; & \| $ \` < >`), `deny` rules for credential folders (`.ssh`, `.aws`…), real read-only mode. Never touches your `settings.json`. |
| **Recovers lost answers** | In `agy`, a single denied command empties the whole answer. The script steers the model away from that and, if it still happens, recovers the report with one extra turn without tools. |
| **Delegates on its own, without naming models** | At every session start, Claude receives a delegation policy and the live model catalog (Antigravity + Claude Haiku/Sonnet subagents). You ask for the task; Claude decides whether to do it itself, delegate to Gemini, or use a subagent. |
| **Picks the model and watches quota** | `-Kind quick/code/hard/refactor/review/research/plan` picks the newest model available on your plan (a Gemini 5 is used automatically once it appears). Checks quota before spending (0 tokens) and stops at 0%. |
| **Native Windows** | PowerShell 7, no WSL or Git Bash. Installer runs from Windows' built-in PowerShell 5.1. |
| **English and Spanish** | Reports and model instructions in English (`-Lang en`, or save with `-Set lang=en`) or Spanish (the script default). |

## Install

### Option A: Claude Code plugin (recommended)

In Claude Code, run:

```
/plugin install antigravity --marketplace itzsebas121/claude-antigravity-skill
```

On Claude Code versions earlier than 2.1.275, in two steps:

```
/plugin marketplace add itzsebas121/claude-antigravity-skill
/plugin install antigravity@antigravity-skill
```

From the terminal: `claude plugin marketplace add itzsebas121/claude-antigravity-skill` and `claude plugin install antigravity@antigravity-skill`.

The plugin ships the skill and automatic delegation (`SessionStart` hook) without touching your `settings.json`. Enable, disable, and update it from `/plugin`. What a plugin cannot do is install programs: the first time it is needed, Claude runs `setup.ps1 -Check` and, with your permission, installs PowerShell 7 and `agy` (see table below). You can also run it yourself: `powershell -NoProfile -ExecutionPolicy Bypass -File setup.ps1` from the skill folder.

### Option B: script

```powershell
git clone https://github.com/itzsebas121/claude-antigravity-skill
cd claude-antigravity-skill
powershell -NoProfile -ExecutionPolicy Bypass -File install.ps1
```

Use only one of the two options: with both, the catalog is injected twice per session. If you switch from the script to the plugin, first run `install.ps1 -RemoveAutoRoute` and delete `~/.claude/skills/antigravity`.

### Requirements

**Windows only for now.** Tested with `agy` 1.5.25 on Windows 11.

The installer checks and installs what is missing (it asks before installing):

| Requirement | How |
|---|---|
| PowerShell 7 | winget (Windows asks for administrator permission) |
| Antigravity CLI (`agy`) | [Google's official installer](https://antigravity.google/docs/cli/install) (verifies SHA-512, current user only) |
| Antigravity sign-in | opens `agy` so you can sign in with Google; you do that yourself |
| Google AI plan | cannot be installed: setup shows how many models you have |
| Git | winget (optional) |
| Claude Code | desktop app or CLI (`-InstallClaudeCli`) |

Options: `-Yes` (no prompts), `-SkipSetup` (only copy the skill), `-Project <path>` (for one project only), `-NoAutoRoute` (without automatic delegation), `-RemoveAutoRoute` (remove it). Check without installing: `setup.ps1 -Check`.

## Automatic delegation

The plugin ships a `SessionStart` hook (with the script install, `install.ps1` adds it to `~/.claude/settings.json` and keeps a backup in `settings.json.bak`). At every session start it prints ~500 tokens with the routing policy and current catalog:

| Task | Who handles it |
|---|---|
| Trivial edit, a question, a single command | Claude itself |
| Searching or reading code across many files | Claude `Explore` subagent on **Haiku** |
| Implementing, fixing with tests, boilerplate | Antigravity `-Kind code` (Neon) · `hard` / `quick` based on difficulty |
| Large refactor · second opinion · docs research | Antigravity `refactor` / `review` (Carbon) · `research` (Hydrogen) |
| Architecture, ambiguous requirements, sensitive code, reviewing delegated work | Claude (Opus) |
| Antigravity out of quota or not installed | Claude subagent on **Sonnet** |

The model list comes from `agy models` (60-minute cache) and Claude subagents use the `haiku`/`sonnet`/`opus` aliases, which always point to the newest version. View the catalog: `agy-delegate.ps1 -Models` (`-Refresh` to skip the cache). Pause: `-Set auto=off`; re-enable: `-Set auto=on`; remove: disable the plugin in `/plugin` or, with the script install, run `install.ps1 -RemoveAutoRoute`. If you say "don't delegate" in a conversation, Claude does not delegate.

## Reports: short, one line, or full

| `-Report` | What it prints |
|---|---|
| `short` (default) | ~10 lines, like the example below |
| `line` | One line if everything succeeded; if anything fails, the full short report |
| `full` | The short report + the model's full answer |

Save it permanently with `agy-delegate.ps1 -Set report=line` (and `-Set lang=en` for English reports). Example of `line`:

```
ANTIGRAVITY OK · gemini-4-hydrogen-medium · 22s · 26402 tok · Files: add.js, add.test.js · verify OK · C:\Users\...\runs\20261207-154457-780
```

### Example short report

```
ANTIGRAVITY · gemini-4-hydrogen-medium · code · 23s · 25034 tok · conv 65c0cf30-…
VERDICT: OK (exit 0)
Summary: Created slugify.js ... and slugify.test.js with 5 test cases ...
Files (actual): slugify.js, slugify.test.js
Model verification: node --test: 5 tests passed, 0 failed
Own verification [node --test]: OK · ℹ tests 5 | ℹ pass 5 | ℹ fail 0
Detail: ~/.claude/antigravity/runs/20261207-135035-124 (full response in response.md)
```

## Direct usage

The path below is for the script install; with the plugin, the script is in the plugin's `skills/antigravity` folder (Claude finds it on its own).

```powershell
pwsh -NoProfile -File "$HOME/.claude/skills/antigravity/agy-delegate.ps1" `
  -WorkDir D:\code\my-app -Kind code -Lang en `
  -Prompt "Add slugify() to src/utils.js with tests" -Verify "npm test"
```

| Parameter | Description |
|---|---|
| `-Prompt` / `-PromptFile` | The task. Prompts longer than 20,000 characters are passed through a file automatically. |
| `-WorkDir` | Project folder. |
| `-Kind` | `quick`, `code` (default), `hard`, `refactor`, `review`, `research`, `plan`. Picks the model. |
| `-Model` | A specific model ID from `agy models` (validated before spending tokens). |
| `-Verify` | Your verification command; re-run at the end (exit 10 if it fails). |
| `-Context "git diff"` | Runs the command and hands its output to the model as a file. Cheap reviews. |
| `-ReadOnly` | Blocks writing files (automatic in `review` and `research`). |
| `-Continue` | Resumes the last conversation for that folder. Only for fix-ups: costs ~2x tokens. |
| `-AddAllow` / `-AllowCommands` | Adds allowed commands / replaces the list. |
| `-TimeoutMin` | 9 by default, to fit within Claude's 10-minute tool limit. |
| `-Report line\|short\|full` | Report level (`-Full` = `full`). |
| `-Models` / `-Refresh` | Live catalog: `agy` models by family, quota, model picked by each `-Kind`, Claude subagents. |
| `-Set key=value` | Saved defaults: `report=line\|short\|full`, `lang=es\|en`, `auto=on\|off`. |
| `-Stats` | Success rate, average seconds, and average tokens per model. |
| `-Lang en` | Report and instructions in English (`es` is the script default). |
| `-SkipPermissions` | Approves everything. Not recommended. |

Exit codes: `0` OK · `1` error · `2` usage · `3` denied · `4` auth · `5` out of quota · `6` timeout · `7` model reports partial/blocked · `10` `-Verify` failed.

## Smoke test

```powershell
pwsh -NoProfile -File tests/smoke.ps1 -Model gemini-4-hydrogen-medium
```

Tested on agy 1.5.25 / Windows 11: task with tests (Hydrogen, Carbon), read-only review with `-Context` (Neon), `-Continue`, disallowed command (the model reports BLOCKED instead of emptying the response), `-Stats`. Recovery after a denial was tested directly with `agy`; in the script tests the model never needed it.

## Security

- The model edits inside `-WorkDir`. Work on a git branch and review the diff.
- A single allowed command can still do a lot (`npm run <script>` runs whatever `package.json` says). Narrow the list with `-AllowCommands` if the task touches scripts or test config.
- Your saved rules in `agy` may still apply; check them with `agy -p /permissions --output-format json`.
- Run folders (`~/.claude/antigravity/runs/`) store your prompts; delete them when you no longer need them.

## License

MIT. Community project, not affiliated with Google or Anthropic. Community ideas: [ACKNOWLEDGEMENTS.md](ACKNOWLEDGEMENTS.md).
