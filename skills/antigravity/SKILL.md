---
name: antigravity
description: Orchestrate coding work by delegating it to Google Antigravity models (Gemini 4 Neon, Carbon, Hydrogen, Orchestrator, or Claude via Antigravity) through the Antigravity CLI `agy`, then verify the result. Use when the user says "usa Antigravity / Gemini / Neon / Carbon / Hydrogen", "delega a Gemini", "que lo programe Antigravity", "delegate to agy/Gemini", or asks Claude to orchestrate while another agent writes the code.
---

# Antigravity: Claude orchestrates, Antigravity models write the code

You (Claude) plan, split the work, delegate the coding to an Antigravity model running headless (`agy -p`), and **verify** the result yourself. The user has already signed in to Antigravity; `agy` uses those cached credentials and the user's Google AI plan quota.

Reply to the user in their language.

## Setup (first use, or when the script cannot find agy)

Run the requirements check. It works in Windows PowerShell 5.1, so it runs even if `pwsh` 7 is missing:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "$HOME/.claude/skills/antigravity/setup.ps1" -Check
```

- Exit 0: ready.
- Exit 1: something is missing. Tell the user what, and with their OK run it again with `-Yes -SkipLogin` to install it: PowerShell 7 via winget (Windows may show a UAC prompt the user must accept), Antigravity CLI via Google's official installer (per-user, no admin), Git via winget. Add `-InstallClaudeCli` only if the user wants the Claude Code CLI.
- Exit 3: Antigravity is installed but not signed in. Sign-in is the user's: open a terminal tab running `agy` (or ask them to run it), they sign in with Google in the browser and close it with Ctrl+C. Never handle their credentials.
- A Google AI plan with the models cannot be bought from here; if `agy models` lists few or no Gemini models, tell the user.

## Delegate

Run with PowerShell 7 (`pwsh`). Calls can take minutes: use a 600000 ms timeout, or run in the background for long tasks.

```powershell
pwsh -NoProfile -File "$HOME/.claude/skills/antigravity/agy-delegate.ps1" -WorkDir "<absolute project path>" -Model <model> -Prompt "<task>" -Verify "<test command>"
```

For long prompts or prompts with many quotes, write the task to a `.md` file first and pass `-PromptFile <path>`.

| Parameter | Use |
|---|---|
| `-Model` | Default `gemini-4-neon-high`. See the routing table. |
| `-Verify "npm test"` | After the model finishes, the script re-runs this command itself and reports the real result (exit code 10 if it fails). Always pass it when the project has tests or a build. |
| `-Conversation <id>` | Continue the same agy conversation to ask for fixes with context. The id is printed on the "Conversación/Conversation" line. |
| `-Mode plan` | The model only proposes a plan; no edits. |
| `-TimeoutMin` | Default 20. |
| `-AllowCommands` | Terminal commands the model may run without asking (default: node, npm, npx, pnpm, yarn, bun, deno, python, py, pip, pytest, uv, git status/diff/log/show, dotnet, go, cargo, tsc, eslint, prettier, vitest, jest, plus read-only Get-ChildItem, Get-Content, Test-Path, Select-String, ls, dir, cat, type, pwd, tree, findstr…). Passing the parameter replaces the whole list, so include the defaults you still need. Chaining with `; & \| $ \`` is never allowed. Anything else is auto-denied and shows up under stderr. |
| `-Lang en` | Instructions to the model and report labels in English (default Spanish). |
| `-SkipPermissions` | Approves EVERYTHING (`--dangerously-skip-permissions`). Only if the user explicitly asks. |

## Choose the model

Model ids change; run `agy models` to see the current list. Typical routing:

| Task | Model |
|---|---|
| Small mechanical edits, renames, boilerplate, writing tests for existing code | `gemini-4-hydrogen-medium` / `-high` (fast, cheap) |
| Normal features and bug fixes | `gemini-4-neon-high` (default) |
| Hard bugs, tricky algorithms | `gemini-4-neon-xhigh` |
| Long, multi-file refactors or migrations | `gemini-4-carbon-high` |
| A large task the model should split into sub-agents itself | `gemini-pro-orchestrator-neon` (or `gemini-pro-orchestrator` / `-argon`) |
| A second opinion from another family, still on the Antigravity quota | `claude-sonnet-5-5-high`, `claude-opus-5-5-high` |

You may run independent subtasks in parallel (separate `-WorkDir`s or non-overlapping files), each with the model that fits it. Never run two writers on the same files.

## Orchestrator loop

1. Understand the request; decide which parts are code to delegate. Write a self-contained prompt: goal, relevant files, constraints, definition of done, and how to test. The model does **not** see this conversation.
2. Run the script with `-Verify` when possible. Read: status, the model's response, stderr (denied commands), changes on disk, and the verification result.
3. **Verify yourself**: read the diff (`git diff`) and check that it matches the request. The model's summary is a claim, not evidence.
4. If something fails, call again with `-Conversation <id>` and a concrete fix instruction including the error output (2-3 rounds at most). If it still fails, fix it yourself or ask the user.
5. Report to the user: which model did what, what you verified, and what is pending.

## Troubleshooting

- Empty response + `auto-denied` in stderr: the model needed a command that is not allowed. Add it to `-AllowCommands` if it is safe, or run it yourself.
- Exit 10: the model says it finished but `-Verify` failed. Read the verification output: it can be the model's fault or the environment's (e.g. on Windows `python` may not be on PATH while `py` is). Fix the command or send the error back with `-Conversation`.
- Exit 1 with `status: ERROR`: wrong model id (check `agy models`), quota exhausted (`agy usage`), or not signed in (run `agy` once interactively).
- Logs of every call (response JSON, stderr, settings used, verification output): `~/.claude/antigravity/logs/`.
