# claude-antigravity-skill

**Claude orchestrates, Google Antigravity models write the code.**

A [Claude Code](https://code.claude.com) skill that delegates work to any Google Antigravity model (Gemini 4 Neon, Carbon, Hydrogen, Orchestrator, or Claude through Antigravity) using the official `agy` CLI, and returns a **short, verified report**.

**It combines the best of 24 community projects** into one PowerShell script, each idea reimplemented and tested on Windows (see [credits](ACKNOWLEDGEMENTS.md)).

[Versión en español](README.md)

## What makes it different

| | |
|---|---|
| **Saves Claude's tokens** | The model must return a JSON report (`--json-schema`); Claude reads about 10 lines instead of the full answer. Short `SKILL.md`, reference files loaded only when needed. |
| **Does not trust the model's "done"** | Compares the files it claims to have changed with the real changes, warns when tests were touched, and re-runs your `-Verify` command itself. |
| **Scoped permissions, no `--dangerously-skip-permissions`** | Per call: a regex of allowed commands with no chaining (`; & \| $ \` < >`), `deny` rules for credential folders (`.ssh`, `.aws`…), a real read-only mode. Your `settings.json` is never modified. |
| **Recovers lost answers** | In agy one denied command empties the whole answer. The script steers the model away from that and, if it still happens, recovers the report with one extra tool-less turn. |
| **Delegates on its own** | At every session start Claude gets a routing policy and the live model catalog (Antigravity + Claude Haiku/Sonnet subagents). You ask for the task; Claude decides whether to do it, hand it to Gemini or to a subagent. |
| **Picks the model and watches quota** | `-Kind quick/code/hard/refactor/review/research/plan` picks the newest model available on your plan (a future Gemini 5 is used automatically). Checks quota before spending (0 tokens) and stops at 0%. |
| **Native Windows** | PowerShell 7, no WSL or Git Bash. The installer runs from Windows' built-in PowerShell 5.1. |

## Install

**Option A: Claude Code plugin (recommended).** In Claude Code:

```
/plugin install antigravity --marketplace itzsebas121/claude-antigravity-skill
```

On Claude Code older than 2.1.275: `/plugin marketplace add itzsebas121/claude-antigravity-skill`, then `/plugin install antigravity@antigravity-skill`. The plugin ships the skill and the automatic-delegation hook without touching your `settings.json`. A plugin cannot install programs: the first time it is needed, Claude runs `setup.ps1 -Check` and, with your OK, installs PowerShell 7 and `agy`.

**Option B: script.** Use only one option, or the catalog is injected twice per session.

```powershell
git clone https://github.com/itzsebas121/claude-antigravity-skill
cd claude-antigravity-skill
powershell -NoProfile -ExecutionPolicy Bypass -File install.ps1
```

It checks and offers to install PowerShell 7 (winget), the Antigravity CLI ([Google's official installer](https://antigravity.google/docs/cli/install)) and Git, and opens `agy` so you can sign in with Google. A Google AI plan with the models cannot be installed; the setup shows how many models you have. Options: `-Yes`, `-SkipSetup`, `-Project <path>`, `-InstallClaudeCli`, `-NoAutoRoute`, `-RemoveAutoRoute`. Tested with agy 1.5.25 on Windows 11.

## Usage

In a new Claude Code session, just ask for the task; no model names needed:

> Add email validation to the signup form, with tests.

Claude picks the executor and says so in one line. You can still be explicit: *"Ask Gemini for a second opinion on my diff"*.

**Automatic delegation.** The plugin ships a `SessionStart` hook (the script installer adds it to `~/.claude/settings.json`, backup in `settings.json.bak`) that prints ~500 tokens: the routing policy (trivial → Claude; codebase search → Explore subagent on Haiku; implement/test → Antigravity `code`; refactor/review/research → Carbon/Hydrogen; architecture and checking delegated work → Opus; no Antigravity quota → Sonnet subagent) plus the live catalog from `agy models` and quota. Claude subagents use the `haiku`/`sonnet`/`opus` aliases, which always map to the newest version. Show the catalog: `-Models`. Pause: `-Set auto=off`. Remove: disable the plugin in `/plugin`, or `install.ps1 -RemoveAutoRoute` for the script install.

**Report level.** `-Report short` (default, ~10 lines), `line` (one line when OK, the short report on any failure), `full` (adds the model's answer). Save it with `-Set report=line`.

Directly:

```powershell
pwsh -NoProfile -File "$HOME/.claude/skills/antigravity/agy-delegate.ps1" `
  -WorkDir D:\code\app -Kind code -Lang en `
  -Prompt "Add slugify() to src/utils.js with tests" -Verify "npm test"
```

Main parameters: `-Kind`, `-Model`, `-Verify`, `-Context "git diff"`, `-ReadOnly`, `-Continue`, `-AddAllow`, `-TimeoutMin` (default 9), `-Report line|short|full`, `-Models`, `-Set key=value`, `-Stats`, `-Lang en`. Full table in the [Spanish README](README.md#uso-directo) and in [`SKILL.md`](skills/antigravity/SKILL.md).

Exit codes: `0` OK · `1` error · `2` usage · `3` denied · `4` auth · `5` quota · `6` timeout · `7` model reports partial/blocked · `10` `-Verify` failed.

## Smoke test

```powershell
pwsh -NoProfile -File tests/smoke.ps1 -Model gemini-4-hydrogen-medium
```

## Security

- The model edits inside `-WorkDir`. Work on a git branch and review the diff.
- One allowed command can still do a lot (`npm run <script>` runs whatever `package.json` says). Narrow `-AllowCommands` when the task touches scripts or test config.
- Rules you saved in agy may still apply; check them with `agy -p /permissions --output-format json`.
- Run folders (`~/.claude/antigravity/runs/`) keep your prompts; delete them when no longer needed.

## License

MIT. Community project, not affiliated with Google or Anthropic. Community ideas: [ACKNOWLEDGEMENTS.md](ACKNOWLEDGEMENTS.md).
