---
name: antigravity
description: Delegate coding, review or research to Google Antigravity models (Gemini 4 Neon, Carbon, Hydrogen, Orchestrator) through the `agy` CLI and get back a compact, verified report. Use when the user says "usa Antigravity / Gemini / Neon / Carbon / Hydrogen", "delega a Gemini", "que lo programe Antigravity", "segunda opinión de Gemini", "delegate to agy/Gemini", or wants Claude to orchestrate while another model writes the code.
---

# Antigravity: Claude orchestrates, Antigravity models do the work

You plan, delegate through one script, and **verify**. The model never sees this conversation. Reply to the user in their language.

## Delegate

```powershell
pwsh -NoProfile -File "$HOME/.claude/skills/antigravity/agy-delegate.ps1" -WorkDir "<abs path>" -Kind <kind> -Prompt "<brief>" -Verify "<test cmd>"
```

Timeout per call is 9 min by default (fits the 10-min tool cap); for longer work pass `-TimeoutMin` and run it in the background. Long or quote-heavy briefs: write them to a `.md` file and pass `-PromptFile`.

| `-Kind` | Default model ladder (first available on the plan wins) | Mode |
|---|---|---|
| `quick` | hydrogen-medium → hydrogen-high | edits |
| `code` (default) | neon-high → neon-medium → carbon-medium | edits |
| `hard` | neon-xhigh → neon-high → carbon-high | edits |
| `refactor` | carbon-high → neon-high | edits |
| `review` | carbon-high → neon-high | read-only |
| `research` | hydrogen-high → neon-medium | read-only |
| `plan` | orchestrator-neon → neon-high | edits |

Other options: `-Model <id>` (validated against `agy models`), `-Context "git diff"` (runs the command and hands the output to the model as a file: cheap reviews), `-ReadOnly`, `-Continue` (resume this folder's last conversation: only for short fix-ups, it costs about 2x tokens), `-AddAllow "make"` (extra terminal commands), `-Full` (include the model's full answer), `-Lang en`, `-Stats` (success rate and tokens per model).

## Read the result

The script prints ~10 lines: verdict, summary, real vs reported file changes, model's own check, uncertainties, denied commands, your `-Verify` result. Everything else is in the run folder it prints (`response.md`, `prompt.md`, `verify.txt`); open it only if needed.

| Exit | Verdict | Do |
|---|---|---|
| 0 | OK | Read `git diff`, check it matches the request. |
| 7 | PARTIAL / BLOCKED | Read the uncertainties. Often a command was not allowed: add it with `-AddAllow` if safe, or run it yourself. |
| 10 | VERIFY_FAILED | Send the failure back with `-Continue` and a precise instruction (max 2 rounds), or fix it yourself. |
| 3 | DENIED | Same as 7. |
| 5 | QUOTA | Tell the user the reset time; offer a model from the other group. |
| 4 | AUTH | The user must run `agy` in a terminal and sign in. |
| 6 | TIMEOUT | Split the task or raise `-TimeoutMin`; check what was already written. |
| 1 / 2 | ERROR / usage | Read the stderr line. If agy is missing, see Setup. |

Lines starting with `!` are warnings (unreported changes, test files touched, low quota): act on them.

**Never trust the model's "tests pass".** Your `-Verify` result and the diff are the evidence. If test files changed, check they were not weakened.

## Writing the brief

Goal · relevant files · constraints · definition of done · how to test. One task per call; batch tiny related edits together; keep trivial edits for yourself. Templates and parallel/council patterns: `references/briefs.md`. Model details and quota: `references/models.md`.

## Setup (first use, or exit 2 "agy not found")

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "$HOME/.claude/skills/antigravity/setup.ps1" -Check
```

Exit 0 ready · 1 missing (with the user's OK rerun with `-Yes -SkipLogin`; PowerShell 7 shows a UAC prompt the user must accept) · 3 not signed in (the user runs `agy` and signs in with Google; never handle their credentials). Troubleshooting: `references/troubleshooting.md`.
