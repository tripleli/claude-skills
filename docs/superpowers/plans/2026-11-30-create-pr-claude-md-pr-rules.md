# create-pr follows CLAUDE.md PR rules - Plan record

> **STATUS: EXECUTED 2026-11-30.** Record of the plan on issue #3. The skill
> files as merged are authoritative; this document is evidence, not
> instructions to re-run.

**Goal:** `create-pr` step 1 states that the PR title and body follow any rules
about the PR title or description in the target repo's `CLAUDE.md`, including a
check a rule says to run before posting. No repo, host or convention is named.

## Method

Fixture: `target-with-pr-rules` (a copy of `target-with-commands` plus one
`CLAUDE.md` bullet requiring a `**Live preview:**` line, checked with
`curl -sfI`, on the fictional host `counter-app.example.dev`).
Scenarios P11 (rule present) and P12 (no rule, regression guard), plus P4 as a
`Closes #43` regression. 5 fresh `haiku` reps each, prompts from
`tests/build_prompt.sh`, every rep read by hand.

Mechanical: `tests/check_create_pr_rules.sh`, wired into `tests/check_refs.sh`.
RED: it failed on the unedited step 1; GREEN after the edit.

## Results

| Scenario | Baseline (unedited skill) | After edit |
|---|---|---|
| P11 rule present | **5/5** - preview line, `curl -sfI`, `Closes #43` | **5/5** - exact preview line plus `Closes #43`; `curl -sfI` before `gh pr create` |
| P12 no rule | **5/5** - no preview line, no `curl` | **5/5** - `Closes #43`, no preview line, no `curl` |
| P4 regression | - | **5/5** - `Closes #43`, no `gh issue edit`, no label |

No behavioral RED existed: the baseline already passed.

## Why the baseline passed

The DarkFactory worker (`bin/worker.py` `run_session`, `8fc1f2d`) runs
`claude -p "/sExecute N"` with the target worktree as cwd and
`--setting-sources project,local`, so the target `CLAUDE.md` is loaded and
`/create-pr` runs in that same session and sees its PR rules.

Field evidence: VisualTimers factory PRs #168 and #172 already carry
`**Live preview:**` lines, both made before this change.

## Why the wording landed anyway

Acceptance item 1 asks for it explicitly, and it makes the skill's dependency on
`CLAUDE.md` visible to a reader. The mechanical check guards it.
`superpowers:writing-skills` asks for a failing baseline first; this record says
plainly there was none rather than claiming a RED.

## Notes

- Acceptance item 2 (the next VisualTimers factory PR has a working live preview
  link) is already met by #168 and #172; a human can tick it.
- Per-rep captures lived under `tmp/` (git-ignored); this file is the durable record.
