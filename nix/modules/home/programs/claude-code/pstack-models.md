pstack model configuration. One line per role. Delete a line to fall back to the skill default
`inherit-parent` or `auto` as a value: the role runs on the parent chat model (omit Task `model` and spawn `generalPurpose`). Alias entries in a panel list still count toward its fan-out
`codex:<model> <effort>` as a value: run that seat through the `ask-codex` skill, not the Agent tool. `codex:astra` is `-m gpt-6.3-astra`, `codex:sol` is `-m gpt-6.2-sol`, and the effort goes in `-c model_reasoning_effort`. Codex is read-only: it investigates, reviews, judges, or proposes, and the Claude model listed on the same line makes every edit
defaults: 3
budget: medium (high)

- feature, refactoring: opus high
- bug-fix: codex:astra xhigh, opus xhigh
- perf-issue: codex:astra xhigh, opus xhigh
- hillclimb: inherit-parent
- judgment and prose: opus high
- arena runners: fable high, opus high, codex:astra high
- arena cross-judge pool: codex:astra high, opus high, inherit-parent
- swarm workers: inherit-parent
- interrogate reviewers: codex:astra high, opus xhigh
