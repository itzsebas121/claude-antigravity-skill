# claude-antigravity-skill

**Claude orchestrates, Google Antigravity models write the code.**

A [Claude Code](https://code.claude.com) skill that delegates coding tasks to any Google Antigravity model (Gemini 4 Neon, Carbon, Hydrogen, Orchestrator, or Claude through Antigravity) using the official `agy` CLI in headless mode, then **verifies** the result by running your tests.

[Versión en español](README.md)

## Why this one

Several skills and MCP servers for `agy` already exist. This one focuses on what they don't cover:

- **Native Windows with PowerShell 7.** No WSL or Git Bash.
- **Scoped permissions without `--dangerously-skip-permissions`.** `agy` does not treat `command(node)` as a prefix (it only matches the exact command), but it does accept `command(regex:...)`. For each call, the script generates a regex rule that allows a list of commands with any arguments and **blocks chaining** (`; & | $ \``). Your `settings.json` is never modified.
- **Independent verification.** With `-Verify "npm test"` the script re-runs your command after the model finishes and exits with 10 if it fails. The model's summary is a claim; the test is the evidence.
- **Every model**, plus a routing guide so Claude picks the right one per task.
- **Spanish and English docs.**

## Requirements

`install.ps1` checks each one and offers to install what is missing:

- **PowerShell 7** (`pwsh`): installed with winget (Windows asks for admin permission).
- **Antigravity CLI** (`agy`): installed with [Google's official installer](https://antigravity.google/docs/cli/install) (SHA-512 verified, per-user).
- **Antigravity sign-in**: the installer opens `agy` so you sign in with Google in the browser; you do the sign-in.
- **A Google AI plan** with the models you want: not installable; the setup shows how many models you have.
- **Git** (optional, for diffs): installed with winget.
- **Claude Code**: desktop app or CLI; pass `-InstallClaudeCli` to install the CLI.

Tested with agy 1.5.25 on Windows 11. It may work on macOS/Linux with `pwsh`, but this is untested.

## Install

Works in the built-in Windows PowerShell 5.1; nothing to install first:

```powershell
git clone https://github.com/itzsebas121/claude-antigravity-skill
cd claude-antigravity-skill
powershell -NoProfile -ExecutionPolicy Bypass -File install.ps1
```

Options: `-Yes` (install without asking), `-SkipSetup` (only copy the skill), `-Project <path>` (install for one project), `-InstallClaudeCli`.

Check requirements without installing anything:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "$HOME\.claude\skills\antigravity\setup.ps1" -Check
```

## Usage

In a new Claude Code session:

> Use Antigravity to add email validation to the signup form. Have Neon do it and verify with `npm test`.

Directly:

```powershell
pwsh -NoProfile -File "$HOME/.claude/skills/antigravity/agy-delegate.ps1" `
  -WorkDir D:\code\app -Model gemini-4-neon-high -Lang en `
  -Prompt "Add slugify() to src/utils.js with tests" -Verify "npm test"
```

Parameters, exit codes and the model routing table are in the [Spanish README](README.md#uso) and in [`SKILL.md`](skills/antigravity/SKILL.md) (English).

Exit codes: `0` OK · `1` agy failed / status not SUCCESS · `2` usage error · `10` the model finished but `-Verify` failed.

## Smoke test

```powershell
pwsh -NoProfile -File tests/smoke.ps1 -Model gemini-4-hydrogen-medium
```

## Security

- The model edits files inside `-WorkDir` (`accept-edits` mode). Work on a git branch and review the diff.
- The regex rule blocks command chaining, but a single allowed command can still do a lot (`npm run <script>`, `node -e`). Tune `-AllowCommands` to your project.
- `-SkipPermissions` approves any command. Use it only in throwaway environments.

## License

MIT. Community project, not affiliated with Google or Anthropic.
