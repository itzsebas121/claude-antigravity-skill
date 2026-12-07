# Models and quota

Model ids change: `agy models` is the source of truth (the script caches it 60 min and refuses ids that are not on the user's plan).

| Family | Use for | Notes |
|---|---|---|
| Gemini 4 Hydrogen (`-low/-medium/-high/-xhigh`) | Mechanical edits, boilerplate, tests for existing code, sweeps | Fastest and cheapest on quota |
| Gemini 4 Neon (`-low/-medium/-high/-xhigh`) | Normal features and bug fixes (default) | Balanced |
| Gemini 4 Carbon (`-low/-medium/-high`) | Long multi-file refactors, careful reviews | Deepest, slowest |
| Orchestrator (`gemini-pro-orchestrator-neon`, `-orchestrator`, `-argon`) | Big tasks the model should split into its own sub-agents | Uses more quota |
| Claude Sonnet/Opus 5.5 via Antigravity | Second opinion from another family | Separate quota group ("3p") |

The suffix is the reasoning effort; prefer changing the suffix over changing the family when a task fails once.

## Quota
`agy usage --json` (0 tokens) returns two groups, each with a 5-hour and a weekly bucket: `gemini-5h`, `gemini-weekly`, `3p-5h`, `3p-weekly`. The script checks it before each call (cached 5 min): it stops with exit 5 when the model's group is at 0% and warns below 10%. Quota is consumed in proportion to token cost, so cheaper models and shorter tasks last longer. A typical small delegated task costs 15-25k Antigravity tokens; `-Continue` about double.
