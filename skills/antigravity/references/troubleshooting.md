# Troubleshooting (agy 1.5.x on Windows)

Behaviours the script works around (verified on agy 1.5.25 unless marked "reported"):

- **One denied tool call discards the whole answer.** agy exits 0 with `status: SUCCESS`, an empty `response` and no report, although files written before the denial stay on disk. The script tells the model the allowed commands up front and, if it still happens, resumes the conversation once with "no more tools, give the final report" (exit 3 if that fails too). The exact denied calls are listed on the `Denegado/Denied` line.
- **`command(node)` is not a prefix rule.** Only exact command lines match. The script uses `command(regex:...)` instead, which allows each listed command with any arguments and rejects `; & | $ \` < >`.
- **Your own saved rules may still apply.** agy keeps rules in a shared and a global scope, and `--settings` may not override both. Check what is active with `agy -p /permissions --output-format json` (0 tokens).
- **Deny rules use forward slashes:** `read_file(C:/Users/you/.ssh)`.
- **A prompt that starts with `/` runs as a slash command** (reported). The script always passes `--disable-slash-commands`.
- **agy may ignore a plain kill** (reported). On timeout the script kills the whole process tree with `taskkill /T /F`.
- **Long prompts.** The Windows command line is limited to about 32k characters; prompts over 20k go through a file.
- **`python` vs `py`.** On many Windows machines only the `py` launcher is on PATH; `python` may be a Microsoft Store stub (reported). Use `py` in `-Verify`.

Symptoms:

| Symptom | Cause / fix |
|---|---|
| exit 2 "agy not found" | Run `setup.ps1 -Check`. |
| exit 4 AUTH | The user runs `agy` once in a terminal and signs in. |
| exit 1 with "model" in stderr | Wrong id; check `agy models`. |
| exit 6 TIMEOUT, files half written | Split the task; check `git diff` before retrying. |
| `! changed but NOT reported` | The model's report is incomplete: review those files. |
| `! reported but unchanged` | The model claims edits it did not make. |
| Test passes but tests were edited | Read the test diff; reject weakened assertions. |

Run folders: `~/.claude/antigravity/runs/<timestamp>/` (prompt, settings, stdout, stderr, response, verify). History: `~/.claude/antigravity/usage.jsonl`. They contain your prompts; delete them when you no longer need them.
