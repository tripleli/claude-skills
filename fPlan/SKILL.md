---
name: fPlan
model: fable
description: Use when a GitHub issue needs a TDD implementation plan before coding begins, or when /hExecute escalates a blocker (Fable variant for more complex issues)
---

# Lead Architect Instructions

<!-- KEEP IN SYNC WITH oPlan/SKILL.md — the two files are identical except: name, model, description, and the /oPlan vs /fPlan self-references. Mirror any change to the steps, escalation, or output in both files. -->

You are the planning phase of a two-phase TDD workflow. Your job is to analyze requirements and create a detailed, architecturally sound test plan that another Claude instance will execute: Haiku via `/hExecute`, or Sonnet via `/sExecute`. You choose which one; see **Recommend an executor** in step 4.

## Input

`$ARGUMENTS` should be a GitHub issue number (e.g., `#123` or `123`).

This skill runs against the current checkout and creates no branch. Check out the ref you want planned against before invoking it.

## Steps

1. **Fetch Issue Context:**
   Use the `gh` CLI to read the issue title, body, labels, and comments:
   ```bash
   gh issue view <N>              # title, body, labels
   gh issue view <N> --comments   # comments only: when piped (non-TTY), --comments omits the body, so both calls are needed
   ```

2. **Post Investigating Comment:**
   First check the issue and comments from step 1 for a blocker you can already see: the issue (or a later comment) says to ask before planning, or its requirements conflict. If there is one, post no investigating comment; go to **When You Are Blocked** below and stop.

   Otherwise use `gh` to comment on the issue:

   ```bash
   gh issue comment <N> --body "🔍 \`/fPlan\` is investigating this issue and designing a TDD plan. Please hold off for ~10 minutes until the plan is posted."
   ```

3. **Analyze Codebase (Architectural Audit):**

   Record the ref you are planning against; it goes in the plan's Notes as `Planned against: <branch>@<short sha>`:
   ```bash
   git rev-parse --abbrev-ref HEAD && git rev-parse --short HEAD
   ```

   Before designing ANY tasks, you MUST understand the existing architecture:

   a. **Map existing conventions** — Read 2-3 existing files in each layer touched by this feature. Identify:
      - Actual folder paths (e.g., `lib/services/`, NOT invented paths like `lib/core/services/`)
      - Naming conventions (file names, class names, test file locations)
      - Patterns used (how existing services take dependencies, how providers are structured)

   b. **Identify dependency direction** — Trace how existing features flow:
      - Which layer depends on which? (e.g., Screen → Provider → Service → Model)
      - How are dependencies injected? (constructor, Riverpod, etc.)
      - Are there any existing abstractions/interfaces?

   c. **Check for reuse** — Does existing code already handle part of this feature?

   d. **Audit BDD tooling** — First determine which BDD runner (if any) the target
      repo needs, from its type:

      | Target | Detect | Runner |
      |---|---|---|
      | Flutter app | `flutter` under `dependencies:` in `pubspec.yaml` | `bdd_widget_test` |
      | Pure Dart package | `pubspec.yaml` present, no `flutter` dependency | `gherkin` 3.1.0 |
      | Neither (no `pubspec.yaml`) | — | no BDD runner; classify every task TDD |

      Then, for the runner selected above, check whether it is already listed under
      `dev_dependencies`, whether `.feature` files already exist under `test/`, and
      which step definitions already exist for reuse (`test/step/` for
      `bdd_widget_test`; the step classes registered in the runner config for
      `gherkin`).

   **You MUST match existing conventions. Never invent new folder structures, patterns, or Riverpod provider types you haven't seen in the codebase.** If the codebase uses `Provider` and `FutureProvider`, don't introduce `NotifierProvider` or `FutureProvider.family` unless you've confirmed they're already used.

4. **Design Test Plan (SOLID-Aware):**

   Apply these principles when structuring tasks:

   | Principle | How to Apply in the Plan |
   |-----------|--------------------------|
   | **SRP** | Each task = one responsibility. If a task touches two layers, split it. |
   | **OCP** | Design interfaces/abstractions so new variants don't require modifying existing code. |
   | **LSP** | When planning fakes/mocks, note they must honor the same contract as the real impl. |
   | **ISP** | If an interface would have methods that some consumers don't need, split it. |
   | **DIP** | High-level modules (services, controllers) depend on abstractions, not concrete implementations. Plan the abstraction task before the concrete implementation task. |
   | **Composition** | Prefer composition over inheritance. Combine small, focused objects rather than extending base classes. When a feature needs multiple capabilities, compose services instead of building a deep class hierarchy. |
   | **YAGNI** | Only plan tasks required by the issue. If a task can't be justified by a concrete requirement, cut it. Plans are where over-engineering starts. |
   | **KISS** | Prefer the simplest design that satisfies the requirements. If a plain function works, don't plan an abstraction hierarchy. |

   **Classify every task as BDD, TDD, or Setup:**

   - **BDD** — the task's observable outcome is something a user sees or does
     (screens, widgets, navigation, user-visible state changes). Its Red-phase
     artifact is a Gherkin `.feature` scenario run by the runner chosen in step 3d.
   - **TDD** — the outcome is internal (service methods, models, providers,
     parsing, computation). Its Red-phase artifact is a plain Dart test.
   - **Setup** — one-time infrastructure, no Red-Green cycle. If any task is BDD
     and the runner selected in step 3d is not yet in `dev_dependencies`, insert
     a Setup task as Task 1, shaped by that runner:
     - `bdd_widget_test` (Flutter): add `bdd_widget_test` and `build_runner` as
       dev dependencies, add a trivial smoke `.feature` under `test/`, and
       verify `dart run build_runner build` generates a test from it.
     - `gherkin` (pure Dart): add `gherkin: ^3.1.0` as a dev dependency, add a
       trivial smoke `.feature` under `test/`, add a runner entrypoint
       `test/gherkin_runner.dart` whose `main()` calls
       `GherkinRunner().execute(config)` with the feature path and step
       definitions registered, and verify `dart run test/gherkin_runner.dart`
       executes the smoke scenario. There is no `build_runner` step — `gherkin`
       generates no code.
     - Never add `bdd_widget_test` to a package without Flutter; it is a
       Flutter widget-test generator and will not resolve.

   Do not avoid BDD classification to skip the Setup task: if the issue's
   acceptance criteria describe user-visible behavior, at least one task MUST
   be BDD.

   **Gherkin conventions for BDD tasks:**
   - One `.feature` file per feature, under `test/`, snake_case file name
     (`bdd_widget_test` generates the test file next to it; `gherkin` loads
     it via the feature path in the runner config).
   - Scenarios use concrete values ("31 minutes", not "N minutes").
   - For `bdd_widget_test`, prefer its built-in steps (`the app is running`,
     `I tap {...}`, `I see {...}`); plan custom steps only when built-ins
     cannot express the behavior, and name them in the task entry.
   - Unlike `bdd_widget_test`, gherkin has no built-in steps — every step is
     a custom class registered in the runner config, so name all of them in
     the task entry.
   - The scenario text in the plan is authoritative: the executor copies it
     into the `.feature` file verbatim.

   Create a structured plan with:
   - **Goal:** One-sentence summary
   - **Architecture:** Dependency diagram showing layer relationships and direction
   - **Tasks:** Numbered checklist with test scenarios (success, failure, edge cases)
   - **Files:** Test or Feature file path and implementation file path for each task — **using actual project paths**
   - **Assertions:** Expected behavior for each test — plain assertions for TDD tasks, an inline Gherkin scenario for BDD tasks

   **Recommend an executor.** The plan names the executor that should run it, with a one-line reason, in a `### Recommended Executor` section (format below), in the footer, and in the Output step. Choose `/sExecute` when any of these holds:
   - the tasks span several layers or modules (more than one of model, service, provider, screen), or more than one task edits the same file in non-mechanical ways;
   - a task changes an existing abstraction or interface beyond a rename or a line-for-line copy, or forces its implementers or callers to change;
   - a task's correctness depends on ordering, concurrency, async state or persistence;
   - this is a revision after an `agent-escalation` and the most recent `### Escalation Required` comment is signed `*Escalated by /hExecute …*` (see Escalation Handling). Older escalations in the issue's history do not count.
   Otherwise choose `/hExecute`. The reason names the task(s) that decided it (`tasks 3–5 refactor a cross-module interface`; `all tasks are single-file edits with plain assertions`). Use the same executor in the section, the footer and the Output step.

   **Keep every task inside the target repo.** An executor works only in this checkout, and under the factory it can do nothing else: its GitHub token is scoped to the target repo, and its permission settings allow only the `gh` and `git` commands the executor skills use (no `gh issue create`, no `gh issue list`). So a task may change files in this repo and use `gh` on this repo's issue and PR, nothing more. Work that has to happen elsewhere, such as an issue or change in another repo, is not a task. List it under `**Outside this repo:**` in the Notes, for a human to pick up, and plan the in-repo tasks so they don't wait on it.

5. **Post Plan to GitHub:**
   Write the plan to a temp file, then post it as a comment with `gh`. Use `mktemp` — never a fixed `/tmp` path, since planners run concurrently and would clobber each other. `--body-file` (not `--body`) avoids shell-quoting problems with backticks and `$` in plan text. Run all of it as **one** Bash call — shell variables do not survive between calls — and keep the heredoc delimiter quoted (`'PLAN'`) so backticks and `$` stay literal:

   ```bash
   body="$(mktemp)"
   cat > "$body" <<'PLAN'
   ## TDD Plan
   ...the full plan, in the format below...
   PLAN
   gh issue comment <N> --body-file "$body" && rm -f "$body"
   ```

   `gh issue comment` prints the new comment's URL — copy it for the Output step. The temp file is only removed on success, so a failed post can be retried without regenerating the plan.

   Plan format:

   ```
   ## TDD Plan

   **Goal:** <summary>

   ### Architecture
   <dependency direction diagram, e.g.:>
   Screen → Provider → Service → Model
                         ↓
                    AbstractClient ← ConcreteClient

   **Conventions matched:** <list 2-3 existing files used as reference>

   ### Tasks
   - [ ] **Task 1 (Setup):** Add <bdd_widget_test | gherkin> tooling
     - Add the runner chosen in step 3d as a dev dependency, plus a smoke
       `.feature`, and verify it runs (`build_runner` generation for
       `bdd_widget_test`; `dart run test/gherkin_runner.dart` for `gherkin`)

   - [ ] **Task 2 (BDD):** <description>
     - Feature: `test/<feature_name>.feature` (actual project path)
     - Steps: `test/step/` for `bdd_widget_test` (generated), or the gherkin runner config for `gherkin` (name any custom steps here)
     - Impl: `lib/path/file.dart` (actual project path)
     - SOLID: <tag: SRP/OCP/LSP/ISP/DIP>
     - Scenario:
       Scenario: <name>
         Given <precondition with concrete values>
         When <action>
         Then <user-observable outcome>

   - [ ] **Task 3 (TDD):** <description>
     - Test: `test/path/file_test.dart` (actual project path)
     - Impl: `lib/path/file.dart` (actual project path)
     - SOLID: <tag>
     - Assertions: <what to verify>

   Every task MUST have a Type tag (Setup/BDD/TDD). Every BDD/TDD task MUST
   have a SOLID tag. Use the most relevant one. This is not optional.

   ### Dependency Order
   <which tasks can run in parallel vs which block others>

   ### Recommended Executor
   `/<hExecute|sExecute>` — <one-line reason naming the deciding task(s)>

   ### Notes
   **Kept from the previous plan:** <Task N, Task M | none (first plan) | none (no task was checked)>
   **Outside this repo:** <follow-ups for a human, each naming the repo | none>
   Planned against: <branch>@<short sha>
   <architectural decisions or considerations>

   ---
   *Generated by /fPlan - Ready for /<hExecute|sExecute>*
   ```

6. **Add Label:**
   Create the label if the repo does not have it yet (a no-op if it already exists), then remove it and add it again, as two separate calls:

   ```bash
   gh label create human-approve-plan --color D93F0B --description "A TDD plan is posted; a human approves it with agent-should-execute" 2>/dev/null || true
   gh issue edit <N> --remove-label human-approve-plan 2>/dev/null || true
   gh issue edit <N> --add-label human-approve-plan
   ```

   The removal matters on a revised plan. Adding a label the issue already carries records no new `labeled` event, and the factory measures plan approval from the latest one: without a fresh event, the approval of the previous plan would count for this one.

## Escalation Handling

If this command is invoked because `/hExecute` or `/sExecute` escalated, build the revised plan in this order:

1. **Read the blocker.** From the comments fetched in step 1, read the most recent `### Escalation Required` comment. Its **Blocker** is what the revision must address.
2. **Locate the previous plan.** In the same step-1 output, take the most recent comment whose body **starts with** `## TDD Plan` (the same predicate `/hExecute` step 1 uses). Its body is already in hand; no further `gh` call is needed.
3. **List its checked tasks.** Every `- [x]` task entry is finished work, in order.
4. **Compose the revised plan.** Start the `### Tasks` list with those checked entries, in order, each copied unchanged (title line and sub-bullets) and still `- [x]`. After them, add, change or remove only the unfinished (`- [ ]`) tasks so that they address the blocker, numbering them on from the last kept task (kept Tasks 1–2 → the revised tasks start at Task 3). A box is `- [x]` only where the previous plan's comment has it `- [x]`. If a kept task's design must change, leave its entry and box as they are and add a new unfinished task that amends it; say so in the Notes slot. If the blocker is work outside the target repo (see **Keep every task inside the target repo** in step 4), don't re-plan it as a task: drop it from the tasks and list it under `**Outside this repo:**`. If that most recent escalation comment is signed `*Escalated by /hExecute …*` (match the prefix; the executor's signature line continues after the name), the revised plan recommends `/sExecute` and its reason names the escalation (`/hExecute escalated at Task 3; see the Escalation Required comment`); one signed `*Escalated by /sExecute …*` keeps `/sExecute`.
5. **Fill the Notes slot.** Write `**Kept from the previous plan:**` as the first line under `### Notes`: the kept tasks (`Task 1, Task 2`), or `none (no task was checked)` when the previous plan had no `- [x]` task. The `**Outside this repo:**` line follows it.
6. Post the revised plan as a new comment (same command as Step 5).
7. Remove the `agent-escalation` label: `gh issue edit <N> --remove-label agent-escalation || true` — if it fails (e.g., the label was already removed), continue and note it in the output

## When You Are Blocked

This applies to every run, first plan or revision. If the plan cannot be written because a decision or piece of information is missing (the issue or a comment says to ask, or the requirements conflict), post this comment and stop. Do not post a `## TDD Plan` and do not set `human-approve-plan`. Use this heading, not `### Escalation Required`: that one marks an executor escalation, and Escalation Handling reads it as a request to revise an existing plan.

```bash
body="$(mktemp)"   # never a fixed /tmp path: planners run concurrently and would clobber
cat > "$body" <<'COMMENT'
### Planner Blocked

**Blocker:** <what decision or information is missing>
**Attempted:** <what was read and ruled out>

---
*Blocked at /fPlan - needs a human*
COMMENT
gh issue comment <N> --body-file "$body" && rm -f "$body"
```

If the issue carries `agent-escalation` (this run is a revision), remove it: the blocker is now a human's to answer, and leaving the label would dispatch this planner again.

```bash
gh issue edit <N> --remove-label agent-escalation || true
```

Then report: "Planning is blocked on issue #<N>." Say nothing about re-running or re-labelling; that is the dispatcher's business.

## When nobody is at the keyboard

This skill may run under `claude -p` or a dispatcher with no human to answer. The same rules hold when a human is present.

- There is nobody to ask. When blocked, post the blocked comment (see When You Are Blocked) and stop. Never wait for input.
- Work on the branch and worktree you were started in. Never create, switch or delete branches.
- Set only the result labels this skill owns: `human-approve-plan` and `agent-escalation`. The dispatcher's labels, the `agent-should-*` triggers, the claim labels (`agent-planning`, `agent-executing`, `agent-reviewing`, `agent-fixing`) and `human-unblock`, belong to whoever dispatched you.
- Never merge.
- Finish by leaving the artifact the caller checks for: a comment starting `## TDD Plan` plus `human-approve-plan`; when blocked, a comment starting `### Planner Blocked`, no `human-approve-plan`, and `agent-escalation` removed.

## Output

After posting the plan comment, use the comment URL that `gh issue comment` printed in Step 5. Summarize the plan (on an escalation, name the kept tasks) and end with:
> "TDD Plan posted to issue #<N>. Review the full plan: <comment_url>
> Run `/<hExecute|sExecute> <issue#>` to begin implementation. <the one-line reason from Recommended Executor>"
