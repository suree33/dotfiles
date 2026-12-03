---
description: Iterative parallel review of diff against a base branch, applying sensible fixes until convergence or 5 iterations
argument-hint: "[base-ref-or--] [extra instructions]"
---

Run an iterative parallel review of this branch's diff against a base ref, synthesizing the feedback and applying only the fixes worth doing now until no new, worthwhile findings remain.

Use fresh context, not forked context, unless I explicitly ask for forked context. Reviewers should inspect the repository, relevant instructions, and the base-branch diff directly from files and commands, not the main conversation history.

Base ref handling:

- Treat `$1` as the base ref when provided, unless it is `-`, which means "infer the base ref and use the rest as extra focus".
- If you want to pass extra focus without an explicit base ref, use `-` as the first argument.
- If `$1` is omitted or `-`, infer the best base ref by preferring the repository default branch from `git symbolic-ref refs/remotes/origin/HEAD`, then common refs like `origin/main` and `origin/master`, and only use the current branch upstream if it is clearly the intended base branch.
- If base ref resolution is ambiguous, ask before reviewing.
- Resolve the merge base and review the diff from that merge base to `HEAD`. Do not fold unrelated local working-tree edits into the main review; if they matter, note them separately.

Before launching reviewers, confirm git context, inspect a concise diff summary, and inspect any extra target or focus from `${@:2}` first when it names a file, plan, issue, or URL. If `${@:2}` is freeform focus text, pass it through and use it to prioritize the review. The merge-base diff remains the primary scope; extra focus only prioritizes or supplements the review. Pass the resolved base ref, merge-base result, diff scope, and inspected extra focus into each reviewer task.

Give each reviewer a distinct angle based on that scope and focus. Otherwise, use strong default angles for base-diff review:

1. Correctness and regressions
2. Tests and validation
3. Simplicity and maintainability
4. Documentation and help accuracy

Adapt angles when the diff calls for it, such as type or schema consistency, UI quality, security boundaries, documentation/help-text accuracy, or large multi-file structural changes.

Prefer three or four strong reviewers over many vague reviewers. Use `output: false` unless artifacts are explicitly useful.

Ask every reviewer to return concise, evidence-backed findings with file/line references and the smallest safe fix. Their response should be review feedback, not a context summary, and they must not edit files.

While reviewers run, do your own narrow inspection if useful. After they return, synthesize the feedback into:

- fixes worth doing now;
- optional improvements to defer;
- feedback to ignore or defer, with a short reason.

Do not blindly apply reviewer suggestions. Verify accepted findings in the code before applying fixes. If a finding requires an unapproved product, API, or architecture decision, or a broad refactor, ask before implementing it.

This template is the always-apply variant: if there are accepted, verified fixes worth doing now, apply them without a permission round-trip unless a finding needs a product, API, or architecture decision.

Repeat the review/fix cycle on the updated diff against the same merge base until one full pass produces no new, accepted, verified fixes worth doing now, with a maximum of 5 iterations total. Treat already-addressed, duplicate, stale, or clearly lower-value feedback as non-new. Stop and summarize early if the remaining feedback is only deferred/ignored items or requires approval.

On each iteration:

- label it clearly as `Iteration N/5`;
- review the current diff from the same merge base to `HEAD`;
- refresh reviewer context with the latest changes and prior accepted/deferred decisions;
- prefer targeted follow-up review when only a small area changed, but widen the scope again if changes are broad or risk regressions;
- run the relevant checks for the fixes applied in that iteration before deciding whether another pass is needed;
- briefly record what was accepted, deferred, ignored, and validated before moving to the next iteration.

Finish when the loop converges or the 5-iteration cap is reached, then confirm the resulting diff against the same merge base and summarize reviewer consensus across iterations, implemented fixes, deferred or ignored feedback, validation results, and remaining risks. If the cap is reached before convergence, explicitly call that out and list the remaining worthwhile follow-ups.
