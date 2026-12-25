# Standard CI, step 7: release the 26 roles

> **For agentic workers:** the line's own session does these tasks (superpowers:executing-plans). Task 2
> repeats for each role as its PR merges. Steps use checkboxes for tracking.

**Goal:** every role is on Galaxy at `v1.0.0`, Michael has his commands, and the spec's done-when is checked.

**Architecture:** no code. This line reads the 26 repositories, pushes the tags the mandate names, and
keeps the release log in the spec under `## Actions performed`.

**Spec:** `docs/superpowers/specs/2026-12-25-standard-ci-design.md`, step 7 and decision 1

**Status:** In progress

## Global constraints

- Only `git -C <checkout> tag v1.0.0 <merge commit>` and `git -C <checkout> push origin v1.0.0`, once per
  role. A tag is never moved, deleted or pushed again.
- One role at a time: the next tag waits until the publish job of the last one has finished.
- "Started" is committed and pushed before the tag, the outcome after it. "Started" without an outcome is
  never run again: it is parked for Michael.
- Merges, rulesets, secrets and the deletion of Galaxy pages are Michael's. This line writes the commands.
- No change in a role's repository. A fault found there goes to that role's line or, once it has merged,
  is parked for Michael with the cause.

## Review focus

1. A role merged with a shared file that differs: it gets no tag (Task 2, step 2).
2. `ci` green on the PR but not on the merge commit: no tag (Task 2, step 1).
3. A publish job that fails: which cause leads to which action, without touching the tag (Task 2, step 5).
4. The deletion loop on Galaxy never names the new namespace (Task 3, step 3).

## Task 1: Release aliases

**Depends on:** nothing

- [x] **Step 1:** `ci` is green on `ae488876de477997e59debc41ff2ded285590483` on `main`, and origin has no
  tag. The publish command and the importer were tried on these files in step 1's plan.
- [x] **Step 2:** Commit and push "started", then push the tag.
- [x] **Step 3:** `publish` is green in the run of the tag. Record the outcome with the run's number.

## Task 2: Release a role (25 times)

**Depends on:** Task 1, and the merge of that role's PR

- [ ] **Step 1:** Fetch in the role's main checkout. The merge commit of its PR is on `origin/main`, the run
  for a push to `main` on exactly that commit has a green `ci`, and origin has no tag `v1.0.0`.
- [ ] **Step 2:** At that commit, `ci.yml`, `tests/lint.sh`, `.ansible-lint` and `tests/requirements.txt`
  equal those of aliases, apart from the differences the mandate allows, and `meta/main.yml` has
  `namespace: michaelrigart`. Galaxy's importer 0.4.45, in scratch, accepts a clean export of the commit.
- [ ] **Step 3:** Commit and push "started".
- [ ] **Step 4:** Push the tag. Watch its run until it has finished.
- [ ] **Step 5:** Record the outcome. If `publish` failed:
  - Galaxy or the network: run the failed job again, at most three times over an hour, then park it;
  - the role's metadata or workflow: park the role with the cause and go on with the others.

## Task 3: Michael's commands

**Depends on:** Task 1 for step 1, the merges of all 26 roles for step 2, all 26 publish jobs for step 3

- [ ] **Step 1:** Merges, per group of ready PRs: a PR is in the command only when, at its head, `ci` is
  green, the shared files pass the comparison of Task 2, step 2, and its own line has an approved
  pre-merge review. Each merge is pinned to that 40-character head, and the loop stops at the first
  failure.
- [ ] **Step 2:** The ruleset `require-ci`: a loop over 26 repositories that skips one that already has it.
  Afterwards, read the rulesets back: 26 active, on the default branch, check `ci` from app 15368, no
  bypass.
- [ ] **Step 3:** Deleting the old pages: `ansible-galaxy role delete MichaelRigart ansible-role-aliases`
  alone, then a look at `michaelrigart.aliases`, then the other 25. The namespace is written out, never
  built from a variable. The key is read by a prompt and does not appear in the command.

Each command goes into a queue note of its own when it is due, and into the final report.

## Task 4: Check the done-when

**Depends on:** Task 2 for all roles

- [ ] **Step 1:** The spec's "Same files" comparison over the 26 roles, for the three canonical files and
  `tests/requirements.txt`: one id each, apart from the allowed differences, which are listed by role.
- [ ] **Step 2:** `ci` is green on the latest commit of `main` in all 26, and `publish` is green for each
  tag.
- [ ] **Step 3:** Every role's PR has its table of old and new checks, and hostname runs on Debian 13.

## Task 5: Finish

**Depends on:** Task 4

- [ ] **Step 1:** Close the queue items the releases settle: the imports of hosts, apache and mongodb, and
  Debian 13 for hostname.
- [ ] **Step 2:** Set the spec and this plan to `Implemented`, with the PR.
- [ ] **Step 3:** `tests/lint.sh` passes, then the final review and Codex's pre-merge review.
- [ ] **Step 4:** Open the PR and follow its CI until it is green.
