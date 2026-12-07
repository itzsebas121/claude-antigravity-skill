# Writing briefs and delegation patterns

## When to delegate (and when not)
Delegate when the work is bulky but well defined: a feature with tests, a mechanical refactor, a codebase sweep, a review of a large diff. Do it yourself when it is a one-line edit, when the brief would be longer than the change, or when it needs this conversation's context that you cannot write down.

## Brief template
```
Goal: <one sentence>
Context: <files / modules involved, relevant decisions already taken>
Do: <concrete steps or requirements>
Do NOT: <what must not change: public API, other modules, test expectations>
Done when: <observable acceptance criteria>
Test: <exact command, which must be allowed, e.g. npm test>
```
The script appends the mandatory rules (allowed commands, no chaining, no plan-and-wait, no weakening tests, 3-strikes stop) and forces a JSON report, so do not repeat them.

## Fix-up rounds
Use `-Continue` with only the delta: the failing output from `verify.txt` plus one precise instruction. Max 2 rounds, then fix it yourself. Resuming costs about 2x the tokens of a fresh call, so for a new unrelated task start fresh.

## Reviews and second opinions (cheap)
`-Kind review -Context "git diff" -Prompt "Review this diff. Max 5 findings, each with file:line, severity and a one-line fix. End with: no blocking issues / fix first."`
Use `-Context "git diff --cached"` for staged changes. Check every finding against the code before acting on it: a finding that cites code that does not exist is dropped.

## Research / reading large code
`-Kind research -Prompt "Find where X is handled. Answer with file:line references only, max 15 lines."` The model reads; you only get the digest.

## Parallel work
Independent tasks can run as parallel calls (separate tool calls, ideally `run_in_background`), each on files the others do not touch. Never two writers on the same files; for overlapping areas use separate git worktrees (`git worktree add ../wt-x -b agy/x`) as `-WorkDir`.

## Council (several models, same question)
For design decisions, run the same read-only brief with `-Model gemini-4-carbon-high`, `-Model gemini-4-neon-high` and, if the user wants another family, `-Model claude-sonnet-5-5-high` (Antigravity quota), in parallel. Compare: where they agree is likely right; where they disagree is what to bring to the user.
