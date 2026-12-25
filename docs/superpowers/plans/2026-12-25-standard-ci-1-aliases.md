# Standard CI, step 1: the canonical files in aliases

> **For agentic workers:** the line's own session does these tasks in order (superpowers:executing-plans);
> they are small and build on each other. Steps use checkboxes for tracking.

**Goal:** the aliases role runs the standard CI, holds the files the other 25 roles copy, and is ready to
publish from a tag.

**Architecture:** `ci.yml` calls only `tests/lint.sh` and `tests/run.sh <image>`. `run.sh` starts the
container on the host, and `cases.sh` holds the checks that run inside it. Publishing is the workflow's
last job.

**Tech stack:** GitHub Actions, bash, Docker, ansible-core 2.21.7, ansible-lint 26.11.1.

**Spec:** `docs/superpowers/specs/2026-12-25-standard-ci-design.md`, step 1

**Status:** Implemented by the pull request from `feat/standard-ci`; Task 5 runs on that pull request

## Global constraints

- Pins, exactly: `ansible-core==2.21.7`, `ansible-lint==26.11.1`, `cryptography==50.0.2`,
  `actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1 # v7.0.1`,
  `actions/setup-python@6d4fd22b20465ccc0f7354476588e8df7c9ca0e0 # v7.1.0`. No other dependency.
- `ci.yml`, `tests/lint.sh` and `.ansible-lint` name nothing that belongs to aliases: 25 roles copy them.
- Images `ubuntu:24.04` and `debian:13`; Python 3.13; runner `ubuntu-24.04`.
- `tasks`, `handlers`, `templates` and `defaults` do not change.
- The Galaxy key appears only as `${{ secrets.GALAXY_API_KEY }}`, in the `env` of the import step.
- No comments beyond the version behind each pinned action.
- Nothing in this plan pushes a tag.

## Review focus

1. A deprecation warning while the command itself succeeds: `lint.sh` fails (Task 1).
2. A second playbook in `tests/` with a syntax error: `lint.sh` finds it without being told (Task 1).
3. A check that fails inside the container: `run.sh` exits non-zero on the host (Task 2).
4. `lint` or `role` failed, cancelled or skipped: `ci` is red, never skipped (Task 3).
5. A pull request or a push to `main`: `publish` does not run; a version tag: it does (Tasks 3 and 5).

## Task 1: The lint contract

**Depends on:** nothing

**Files:** modify `tests/lint.sh`, `.ansible-lint`, `tests/requirements.txt`

**Interfaces:** produces `tests/lint.sh`, without arguments, exit 0 only when every playbook in `tests/`
parses, `ansible-lint` passes and neither prints a deprecation warning. It needs `ansible-playbook` and
`ansible-lint` on the `PATH` and an inventory at `tests/inventory`. It also sets a rule for all 26 roles:
every YAML file directly in `tests/` is a playbook. Task files, variables and other YAML go in a folder
below it. aliases already follows that; apache, git, iptables, mysql, nginx and rabbitmq move eleven files
in their own step.

- [x] **Step 1:** Show that today's script misses a case: with a second playbook `tests/broken.yml` that
  has a `hosts:` line and an unknown play key, today's syntax check still exits 0.
- [x] **Step 2:** Set `.ansible-lint` to `profile: production`, `strict: true`, `offline: true`, and add
  `cryptography==50.0.2` to `tests/requirements.txt`.
- [x] **Step 3:** Rewrite `tests/lint.sh`:
  - it exports `ANSIBLE_DEPRECATION_WARNINGS=true` and works from the role's root;
  - all of `tests/*.yml` and `tests/*.yaml`, with `nullglob` and without looking inside them, go in one
    `ansible-playbook -i tests/inventory --syntax-check` call, then `ansible-lint` runs without options;
  - both write to the terminal and to a temporary log that is removed on exit;
  - the log is searched with `grep -Ei 'deprecat(ion ?warning|ed\])'`; a match prints
    `FAILED: a deprecation warning` to stderr and exits 1.
- [x] **Step 4:** Run it unchanged: exit 0 and `Profile 'production' was required, and it passed`. With a
  task without a name: non-zero.
- [x] **Step 5:** Run it with a stand-in `ansible-lint` first on the `PATH` that exits 0, so that only the
  syntax check can fail. Without a broken playbook: exit 0. With the broken play in `tests/broken.yml`
  and in `tests/broken.yaml`, and with `host:` for `hosts:` in a second playbook beside a valid
  `tests/test.yml`: non-zero each time. With a stand-in that prints `[DEPRECATION WARNING]: x`: exit 1 with the `FAILED`
  line. Remove every change.
- [x] **Step 6:** Commit: `Lint every test playbook with the shared settings`

## Task 2: One entry point for the tests

**Depends on:** Task 1 (`tests/requirements.txt`)

**Files:** rename `tests/run.sh` to `tests/cases.sh` with `git mv`; create `tests/run.sh`

**Interfaces:** produces `tests/run.sh <image>`, run on the host, exit 0 only when every check passes in a
fresh container of that image. Without an image it prints `usage: tests/run.sh <image>` and fails.

- [x] **Step 1:** Rename. `cases.sh` keeps its content byte for byte.
- [x] **Step 2:** Write `tests/run.sh`: `docker run --rm`, the role mounted read-only at `/role`, running
  `/role/tests/cases.sh`.
- [x] **Step 3:** Run it for `ubuntu:24.04` and `debian:13`: both end with `PASS`, exit 0.
- [x] **Step 4:** In `cases.sh`, expect mode `600` instead of `644`: `run.sh` exits 1 with
  `FAIL: /etc/aliases has the wrong mode or owner`. Restore it. Run it without an argument: usage,
  non-zero.
- [x] **Step 5:** Commit: `Start the role's tests from the host`

## Task 3: The workflow

**Depends on:** Tasks 1 and 2 (it calls both scripts)

**Files:** modify `.github/workflows/ci.yml`

**Interfaces:** produces the check `ci`, and the file the other roles copy. They change nothing in it but
the list under `image:`.

- [x] **Step 1:** Add the trigger `push: tags: "v[0-9]+.[0-9]+.[0-9]+"` beside `pull_request` and pushes to
  `main`.
- [x] **Step 2:** Write the four jobs of the spec's Design section. `role` gets the image through
  `env: IMAGE` and installs the requirements like `lint`. Time limits in minutes: `lint` 15, `role` 30,
  `ci` 5, `publish` 15.
- [x] **Step 3:** Check the `ci` step's command with `success success` (exit 0) and with `failure`,
  `cancelled` and `skipped` in either place (each exit 1).
- [x] **Step 4:** Read the finished file with a YAML parser and assert when each job runs: the triggers are
  exactly `pull_request`, `push.branches: [main]` and `push.tags: ["v[0-9]+.[0-9]+.[0-9]+"]`; `publish`
  has `if: github.ref_type == 'tag'` and `needs: ci`; `ci` has `if: always()` and needs `lint` and
  `role`. The assertions fail for a file without the tag trigger and for one whose `publish` condition is
  `github.event_name == 'push'`.
- [x] **Step 5:** Take the publish command and its `env` from the file itself, replace only the address and
  the key, and run it in an otherwise empty environment with `GITHUB_REF_NAME=v1.0.0`,
  `GITHUB_REPOSITORY_OWNER=michaelrigart` and `GITHUB_REPOSITORY=michaelrigart/ansible-role-aliases`,
  against the local stand-in for Galaxy. It receives `github_user=michaelrigart`,
  `github_repo=ansible-role-aliases`, `github_reference=v1.0.0` and the key; the output does not hold the
  key; a successful import exits 0 and a failed one 1.
- [x] **Step 6:** `tests/lint.sh` passes with the new workflow.
- [x] **Step 7:** Commit: `Run the standard CI and publish from a version tag`

## Task 4: Metadata and README

**Depends on:** nothing

**Files:** modify `meta/main.yml`, `README.md`

- [x] **Step 1:** Add `namespace: michaelrigart` as the first key of `galaxy_info`, and use
  `michaelrigart.aliases` in the README's example.
- [x] **Step 2:** Galaxy's importer 0.4.45, in scratch, loads the role: name `aliases`, namespace
  `michaelrigart`, no error. `MichaelRigart.` appears nowhere in `README.md`, `meta` or `tests`, and
  `michaelrigart.aliases` appears in the README. Each fails on the files of `origin/main`.
- [x] **Step 3:** `tests/lint.sh` passes.
- [x] **Step 4:** Commit: `Publish under the michaelrigart namespace`

## Task 5: On GitHub

**Depends on:** Tasks 1 to 4, the final review and Codex's approval

- [ ] **Step 1:** Push the branch and open the PR, with the table of old and new checks and a link to the
  spec. `lint`, both `role` jobs and `ci` are green; `publish` is skipped.
- [ ] **Step 2:** Push one commit that makes `cases.sh` fail. `ci` must turn red, not skipped. Then put the
  branch back on the reviewed head with `--force-with-lease`, and wait for green.
- [ ] **Step 3:** After the merge, before any tag: the run on `main` has a green `ci` and a skipped
  `publish`.

## Old and new

| Today | Where it runs now |
|---|---|
| Syntax check of `tests/test.yml` | `tests/lint.sh`, every playbook in `tests/` |
| `ansible-lint`, profile `production`, offline | the same, plus `strict`: a warning fails too |
| No deprecation warning in either | the same |
| `tests/run.sh` in `ubuntu:24.04` and `debian:13` | `tests/cases.sh`, unchanged, started by `tests/run.sh` |
| On pull requests and pushes to `main` | the same, and on version tags |
