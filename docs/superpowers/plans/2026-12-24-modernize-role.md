# Modernize the aliases role: implementation plan

> **For agentic workers:** the line's own session does these tasks in order (superpowers:executing-plans);
> they are small and build on each other. Steps use checkboxes for tracking.

**Goal:** current Ansible syntax, a failing `newaliases` that fails the play, and CI that proves the role
on Ubuntu 24.04 and Debian 13.

**Architecture:** one bash script applies the role inside a fresh container, a second runs the syntax check
and the linter. The workflow only calls those two, so a local run and CI are the same.

**Tech stack:** ansible-core 2.21.7, ansible-lint 26.11.1, bash, Docker, GitHub Actions.

**Spec:** `docs/superpowers/specs/2026-12-24-modernize-role-design.md`

**Status:** In progress

## Global constraints

- `aliases_list`, the template and the Galaxy name do not change; the handler stays named `aliases_update`.
- Pins, exactly: `ansible-core==2.21.7`, `ansible-lint==26.11.1`, `actions/checkout`
  `3d3c42e5aac5ba805825da76410c181273ba90b1` (v7.0.1), `actions/setup-python`
  `6d4fd22b20465ccc0f7354476588e8df7c9ca0e0` (v7.1.0). No other dependency.
- Images: `ubuntu:24.04` and `debian:13`.
- `[DEPRECATION WARNING]` in any output is a failure. The `CryptographyDeprecationWarning` from
  ansible-core's own code is not one.
- No comments in the files beyond the one `noqa` and the version behind each pinned action.

## Review focus

- **Several aliases, one with two recipients** (`root, admin@example.com`): both entries reach Postfix's
  database. Pinned in Task 1, case 2.
- **A playbook with its own `aliases_update` handler** replaces the role's. It rests on the handler's exact
  name; checked by hand in Task 2, since a second test playbook for one name is not worth its upkeep.

### Task 1: Role test, and a handler that reports failure

**Depends on:** none

**Files:** create `tests/run.sh`, `tests/requirements.txt`, `tests/roles/aliases` (link to `../..`); modify
`tests/test.yml`, `handlers/main.yml`

**Interfaces:** produces `tests/run.sh`, no arguments, run as root in a fresh container with the repository
at `/role`; exit 0 and a last line `PASS`, or non-zero. Produces `tests/requirements.txt`, the two Python
pins, for Task 3.

- [ ] **Step 1:** `tests/test.yml`: one named play on `all`, `become: true`, with the role `aliases`.
- [ ] **Step 2:** `tests/run.sh`, with `set -euo pipefail`, `ANSIBLE_DEPRECATION_WARNINGS=true` and every
  play's output kept. It installs `python3-venv`, then `ansible-core` in a virtual environment with
  `tests/requirements.txt` as the constraints file, and applies every play with
  `-i tests/inventory -c local`. Cases, in order:
  1. Without a mail server: `/etc/aliases` is exactly `postmaster: root`, and `stat -c '%a %U %G'` gives
     `644 root root`.
  2. After installing `postfix`, with `postmaster: first` and `webmaster: root, admin@example.com`:
     `postalias -q` on `postconf -h alias_database` returns `first` and `root, admin@example.com`.
  3. The same again: the recap has `changed=0`.
  4. After `postconf -e alias_database=hash:/nonexistent/aliases`, with `postmaster: second`: the play exits
     non-zero, and its output shows it reached `RUNNING HANDLER`.
  5. No `[DEPRECATION WARNING]` in any of that output.
- [ ] **Step 3:** run it on both images; expect case 4 to fail, because the old handler hides the error:
  `docker run --rm -v "$PWD:/role:ro" debian:13 /role/tests/run.sh` (and `ubuntu:24.04`).
- [ ] **Step 4:** `handlers/main.yml`: `ansible.builtin.shell`, running
  `if command -v newaliases >/dev/null; then newaliases; fi`, with `changed_when: true`.
- [ ] **Step 5:** run Step 3's commands again; expect `PASS` on both. Then, in scratch copies on one image:
  - take the handler's `newaliases` call out: case 2 fails;
  - let the play call a small module that returns a deprecation, and nothing else changed: only case 5 fails.
- [ ] **Step 6:** commit: `Fail the play when newaliases fails`.

### Task 2: Current syntax, held by the linter

**Depends on:** Task 1

**Files:** create `tests/lint.sh`, `.ansible-lint`; modify `tasks/main.yml`, `handlers/main.yml`,
`meta/main.yml`, `defaults/main.yml`

**Interfaces:** produces `tests/lint.sh`, no arguments, for Task 3. It expects `ansible-playbook` and
`ansible-lint` on `PATH`, works from any directory, and exits non-zero when either fails or prints
`[DEPRECATION WARNING]`.

- [ ] **Step 1:** `.ansible-lint` with `profile: production`, and `tests/lint.sh`, which runs
  `ansible-playbook -i tests/inventory tests/test.yml --syntax-check` and then `ansible-lint --offline`,
  prints each one's output and checks it. Without `--offline` the linter first installs the role under a name
  it builds from the folder and the author, and stops because that name is not a valid Galaxy one.
- [ ] **Step 2:** run `tests/lint.sh`; expect `ansible-lint` to fail on the four role files.
- [ ] **Step 3:** fix them. `tasks/main.yml`: `Configure /etc/aliases`, `ansible.builtin.template`,
  `mode: "0644"`. `handlers/main.yml`: `# noqa: name[casing]` on the name's line. `meta/main.yml`:
  `galaxy_tags: [system]` for `categories`, `min_ansible_version: "2.21"`, Ubuntu `noble`, Debian `trixie`.
  `defaults/main.yml`: a final newline, and layout.
- [ ] **Step 4:** run `tests/lint.sh`; expect exit 0. Then put a stand-in that prints
  `[DEPRECATION WARNING]` and exits 0 first on `PATH`, once for `ansible-playbook` and once for
  `ansible-lint`; expect a non-zero exit naming that command each time.
- [ ] **Step 5:** run Task 1's two containers again; expect `PASS`. By hand, on one image: a play with the
  role and its own `aliases_update` handler runs only its own.
- [ ] **Step 6:** commit: `Update the role to current Ansible syntax`.

### Task 3: Workflow and README

**Depends on:** Tasks 1 and 2

**Files:** create `.github/workflows/ci.yml`; modify `README.md`

- [ ] **Step 1:** `ci.yml`, on `pull_request` and on `push` to `master`, `permissions: contents: read`, both
  jobs on `ubuntu-24.04` with `persist-credentials: false` on the checkout.
  - `lint`: Python 3.13, `pip install -r tests/requirements.txt`, `tests/lint.sh`.
  - `role`: a matrix over the two images with `fail-fast: false`, running Task 1's `docker run` command.
- [ ] **Step 2:** `README.md`: a Requirements section (ansible-core 2.21 or later; tested on Ubuntu 24.04 and
  Debian 13), and a note that the play now fails when `newaliases` fails, while a server without
  `newaliases` is still skipped.
- [ ] **Step 3:** run `tests/lint.sh` (it reads the workflow too); expect exit 0.
- [ ] **Step 4:** commit: `Run the checks on every pull request`.

### Finish

- [ ] Run `tests/lint.sh` and both containers on the final commit; set this plan's and the spec's Status to
  `Implemented` with the PR reference once it is known.
- [ ] Final whole-branch review, then Codex's pre-merge review, then the PR. CI green on the PR is Done
  when 3.
