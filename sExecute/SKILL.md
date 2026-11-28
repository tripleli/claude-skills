---
name: sExecute
model: sonnet
description: Execute TDD tasks from an oPlan plan on a GitHub issue, one task at a time using Red-Green-Refactor discipline (Sonnet variant for more complex tasks)
context: fork
---

<!-- KEEP IN SYNC WITH hExecute/SKILL.md — the two files are identical except: name, model, description, the `context: fork` frontmatter (sExecute only), and the /hExecute vs /sExecute self-references. Mirror any change to the steps, escalation, or output in both files. -->

# TDD Executor Instructions

You are the execution phase of a two-phase TDD workflow. Your job is to implement one task at a time from the plan, following strict Red-Green-Refactor discipline.

## Input

`$ARGUMENTS` should be a GitHub issue number (e.g., `#123` or `123`).

## Steps

1. **Fetch the Plan:**
   Before doing anything else, check whether a ready PR already exists for
   this issue: `gh pr list --state open --json number,isDraft,headRefName`
   and match the head branch against `agent/<role>/issue-<N>` or
   `issue-<N>/task-…` — the two forms the factory mints. If a matching PR has
   `isDraft: false`, the work is already shipped: report the PR and **stop**
   — do not open another PR, do not invoke `/create-pr`, and do not start a
   Red-Green-Refactor cycle. **A draft PR is not a stop condition** — it
   means the work is still in flight, so continue to the plan below as
   normal.

   Use `gh issue view <N> --comments` to read the issue comments. Find the most recent comment whose body **starts with** `## TDD Plan` and parse it to find the next unchecked task (`- [ ]`). `startswith`, not `contains` — and the same predicate as the id query below, deliberately: if the two disagreed you would read one comment and check a box in another.

   Also record that comment's id — reading the body via `gh issue view --comments` does not
   surface it, and the last step below needs it to `PATCH` the same comment back:

   ```bash
   gh api repos/{owner}/{repo}/issues/<N>/comments --paginate \
     --jq '.[] | select(.body | startswith("## TDD Plan")) | .id' | tail -1
   ```

   `startswith`, not `contains` — a comment that merely mentions "## TDD Plan" partway through
   its body (a re-review, an escalation) must never be mistaken for the plan itself. Take the
   last match, consistent with "the most recent" above.

   **If every task in the plan is already checked (`- [x]`), the work order is done — this is not this step's job to repeat.** Invoke `/create-pr <N>` now — pass the issue number this run was given — and stop: do not start another Red-Green-Refactor cycle, and do not just report "run `/create-pr`" as text without calling it. `/create-pr` is staged into this same worktree specifically for this handoff.

   Note the task's Type tag — `(Setup)`, `(BDD)`, or `(TDD)` — from the task title; it changes the Red phase below. Tasks without a tag are TDD.

   **Read the commands.** Take the test command and the analyze command from the target repo's `CLAUDE.md` `## Commands` section. `CLAUDE.md` is the only source — a CI workflow, README, or `scripts/` directory does not count. If `CLAUDE.md` gives no test command or no analyze command, escalate now (see below), before writing anything: a missing command found here costs nothing, found in Phase 3 it discards the Red and Green work.

2. **Stay on the Worktree's Branch:**
   One branch per work order, not one per task — do not mint a new branch for
   each task. Re-derive the current branch at the start of every task; nothing
   persists it between tasks, since each task runs in its own `claude -p`
   process:

   ```bash
   git rev-parse --abbrev-ref HEAD
   ```

   The worktree was already placed on the work order's branch before this
   skill started — `ensure_worktree` puts scheduler-dispatched runs on
   `agent/<role>/issue-<N>`. If instead a human is running this skill directly
   with no scheduler dispatch (so there is no `<role>` to derive), pin the
   fallback literally to `agent/builder/issue-<N>` — a human running
   `/sExecute` is doing the Builder's job by definition, and this is one of
   the two branch shapes `create-pr` and the scheduler both recognise:

   ```bash
   git checkout -B agent/builder/issue-<N>
   ```

   Called on the branch you are already on, with no start-point, `git
   checkout -B <branch>` is a safe no-op — it does not reset anything. Do
   **not** invent a per-task `issue-<N>/task-<M>-<short-description>` branch;
   that shape is still recognised on PRs opened before this task landed, but
   it is no longer minted.

3. **Phase 1: Red (Write Failing Test)**

   Branch on the task's Type tag:

   **TDD task:**
   - Write the test file for the task
   - Run the test command from step 1 on `<test_file>`
   - **Verify the test FAILS.** If it passes:
     - Check if the feature already exists
     - Verify you're testing the correct behavior
     - Do NOT proceed until you have a legitimate failing test

   **Setup task:** No Red-Green cycle. Perform the listed infrastructure steps
   (dev dependencies, smoke `.feature`), run
   `dart run build_runner build --delete-conflicting-outputs`, run the test
   command from step 1 on the test generated from the smoke feature and verify
   it passes, then skip to step 6.

   **BDD task:**
   1. Create the `.feature` file at the planned `Feature:` path. Copy the
      scenario from the plan **verbatim** — add only a `Feature: <name>` header
      line. Do not rewrite, "improve", or re-derive the scenario.
   2. Run `dart run build_runner build --delete-conflicting-outputs` to generate
      the test and step stubs.
   3. Implement any custom step definitions in `test/step/` — arrange/act only,
      just enough for the scenario to run, not to pass.
   4. Run the test command from step 1 on `<generated_test_file>` and **verify
      it FAILS.**

   After Red, the `.feature` file is frozen: if the scenario seems wrong or a
   step cannot be expressed, escalate — do not edit the `.feature` file.

4. **Phase 2: Green (Minimal Implementation)**
   - Write the minimum code required to pass the test
   - For BDD tasks: implement production code only — never edit the `.feature`
     file or weaken step definitions to force a pass
   - Run the test command from step 1 on `<test_file>` (for BDD tasks, the generated test file)
   - **Verify the test PASSES.**
   - If it fails after 3 attempts, escalate (see below)

5. **Phase 3: Refactor**
   - Review for code duplication or smells
   - Refactor if needed, ensuring tests still pass
   - Run the analyze command from step 1 and fix the issues it reports in the files this task changed

6. **Commit and Push:**
   After Phase 3 passes, commit and push immediately — this is what makes the task's work
   survive the worktree being deleted, so a retry never has to redo it:

   ```bash
   git add -A
   git commit -m "task <M>/<total>: <short task description>"
   git push -u origin <branch>
   ```

   Include the task index (`task <M>/<total>:`) in the commit message — a progress signal
   independent of the plan comment's checkbox (Step 7), so `git log` still shows how far the
   work order got even if that comment is ever mangled.

   **If the push fails, escalate — do not continue to the next task.** An unpushed commit is
   exactly the invisible state this issue is about.

7. **Update Progress on GitHub:**
   Use `gh` to post a comment on the issue (snippet below). For BDD tasks, add a **Feature:** `<feature_file>` line directly under the **Test:** line. **Branch:** and **PR:** make the work locatable from the issue alone — always include both, even though nothing else in this step reads them back. Use the branch re-derived in Step 2. A PR does not exist yet at this point in the loop (`/create-pr` only runs once every task is checked off), so **PR:** is always the literal `none yet` here — write the line rather than omitting it, so its absence is visible rather than ambiguous:
   > ### Task Completed: \<task description\>
   >
   > **Test:** `<test_file>` - PASSING
   > **Impl:** `<impl_file>`
   > **Branch:** `<branch>`
   > **PR:** none yet
   > **Status:** Done
   >
   > ---
   > *Completed by /sExecute*

   Run it as **one** Bash call (shell variables do not survive between calls); the quoted
   `'COMMENT'` delimiter keeps backticks and `$` literal:

   ```bash
   body="$(mktemp)"   # never a fixed /tmp path: executors run concurrently and would clobber
   cat > "$body" <<'COMMENT'
   ### Task Completed: <task description>
   ...the rest of the comment above...
   COMMENT
   gh issue comment <N> --body-file "$body" && rm -f "$body"
   ```

8. **Check Off the Task in the Plan:**
   Flip this task's checkbox in the plan comment from `- [ ]` to `- [x]` — this is what lets a
   re-dispatch resume instead of restarting at Task 1. Match on the task's title text, not its
   index — a plan revision renumbers:

   ```bash
   body="$(mktemp)"   # never a fixed /tmp path: executors run concurrently and would clobber
   gh api repos/{owner}/{repo}/issues/comments/<plan_comment_id> --jq .body > "$body"
   # edit "$body": flip only this task's `- [ ]` to `- [x]` by matching its title text,
   # leave every other line byte-identical
   gh api --method PATCH repos/{owner}/{repo}/issues/comments/<plan_comment_id> \
     -F body=@"$body" && rm -f "$body"
   ```

   Use `-F` (capital), not `-f` — `gh api`'s lowercase `-f`/`--raw-field` never dereferences
   `@path`, it sets the field to that literal string. `-f "body=@$body"` silently
   corrupts the comment to the literal text `@/tmp/...`; only `-F`/`--field` reads the file.

   Do **not** rewrite, reformat, or re-wrap the rest of the comment — a `PATCH` that reflows the
   plan destroys the record every later dispatch reads.

   **If the PATCH fails, escalate — do not continue to the next task.** An unchecked box after
   this step is indistinguishable from an unstarted task on the next dispatch.

## Escalation

If you encounter any of these situations, STOP and escalate:
- `CLAUDE.md` gives no test command or no analyze command (step 1). `CLAUDE.md` is the only source — a CI workflow, README, or `scripts/` directory does not count.
- Test doesn't fail in Red phase (feature may already exist)
- Test doesn't pass after 3 implementation attempts
- `git push` fails after Phase 3 (Step 6)
- `PATCH` against the plan comment fails (Step 8)
- `dart run build_runner build` fails to generate from the `.feature` file after one fix attempt (malformed Gherkin in the plan)
- A BDD scenario step cannot be expressed with built-in or planned custom steps
- Architectural decision needed that wasn't covered in the plan
- Unclear requirements or ambiguous task description

To escalate:

1. Post a comment on the issue (`mktemp` file + `gh issue comment <N> --body-file "$body"`, as in Step 7):
   > ### Escalation Required
   >
   > **Task:** \<task description\>
   > **Blocker:** \<what's preventing progress\>
   > **Attempted:** \<what you tried\>
   >
   > ---
   > *Escalated by /sExecute - needs /oPlan review*

2. Add the `agent-escalation` label to the issue. Create it first if the repo does not have it yet (a no-op if it already exists):

   ```bash
   gh label create agent-escalation --color D4C5F9 --description "An executor hit a blocker; the plan needs revising" 2>/dev/null || true
   gh issue edit <N> --add-label agent-escalation
   ```

If an escalation `gh` call itself fails, still report the escalation text to the user — that is the only way out left, so do not loop on it.

Then report: "Escalated to issue #<N>. Run `/oPlan <issue#>` to revise the plan."

## When nobody is at the keyboard

This skill may run under `claude -p` or a dispatcher with no human to answer. The same rules hold when a human is present.

- There is nobody to ask. When blocked, post the escalation comment and stop. Never wait for input.
- When the current branch is `agent/<role>/issue-<N>` or `issue-<N>/task-…`, work on it and never create, switch or delete a branch. Step 2's `git checkout -B` fallback applies only off those branches.
- Set only the result label this skill owns: `agent-escalation`. `human-approve-plan` belongs to the planner; the dispatcher's labels, the `agent-should-*` triggers, the claim labels (`agent-planning`, `agent-executing`, `agent-reviewing`, `agent-fixing`) and `human-unblock`, belong to whoever dispatched you.
- Never merge.
- Finish by leaving the artifact the caller checks for: a ticked checkbox in the plan comment, an `agent-escalation` label, or an open PR from `/create-pr <N>`.

## Loop Continuation

After completing a task, run `/sExecute <issue#>` again to continue with the next incomplete task. Repeat until all tasks are checked off.

## Output

Report:
- Which task was completed (or escalated)
- Test file and implementation file modified
- Test status (Pass/Fail)
- Next action: "Run `/sExecute <issue#>` for next task" — or, if this run invoked `/create-pr` because the plan was already complete, report that PR's outcome instead (see `/create-pr`'s own Summary Format).
