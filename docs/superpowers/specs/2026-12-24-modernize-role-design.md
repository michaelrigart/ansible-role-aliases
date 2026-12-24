# Bring the aliases role up to date with current Ansible

**Status:** Implemented by the pull request from `feat/modernize`
**Sign-off:** Michael, 2026-12-24: "I follow your recommendations", asked to sign this spec including the
exception for ansible-core's own warning
**Size:** about 100 lines of non-test code (added plus deleted), plus a test script of about 50
lines. It rests on a scratch version of the role files that passes the linter, and one workflow.

## Summary

- **Goal.** The role uses current Ansible syntax and is checked on every pull request; people who use
  it today change nothing.
- **Done when.** It works on Ubuntu 24.04 and Debian 13, passes the syntax check and `ansible-lint`
  without deprecation warnings, and a GitHub Actions workflow proves both on every PR.
- **Behaviour change.** A failing `newaliases` fails the play. Until now it was hidden.
- **CI also runs the role** on both systems, beyond the two checks asked for.
- **Four pinned dependencies,** in CI only.
- **Supported versions** in the Galaxy metadata become Ubuntu 24.04, Debian 13 and Ansible 2.21.

## Mandate

- **Goal.** Bring the role up to date with ansible-core 2.21 without changing how people use it.
- **Done when.**
  1. On `ubuntu:24.04` and `debian:13`, `tests/run.sh` passes: every case under Tests.
  2. `ansible-playbook --syntax-check` and `ansible-lint` (profile `production`) exit 0, and Ansible
     prints no `[DEPRECATION WARNING]` for the role. One notice is exempt: the one ansible-core's own
     code causes on import (see Risks).
  3. A GitHub Actions workflow runs 1 and 2 on every pull request, and it is green on this PR.
  4. The README names the behaviour change and the supported versions.
- **May touch.** Only the repository `michaelrigart/ansible-role-aliases`, on `feat/modernize`. Not
  `master`, not the forge's settings, not the sibling role repositories.
- **Increments.** One.
- **Dependencies.** CI only; the role itself gains none. Each was looked up at its registry, is the
  intended project, and is more than seven days old:
  - `actions/checkout` v7.0.1 (`3d3c42e5aac5ba805825da76410c181273ba90b1`),
    https://github.com/actions/checkout
  - `actions/setup-python` v7.1.0 (`6d4fd22b20465ccc0f7354476588e8df7c9ca0e0`),
    https://github.com/actions/setup-python
  - `ansible-core` 2.21.7, https://pypi.org/project/ansible-core/
  - `ansible-lint` 26.11.1, https://pypi.org/project/ansible-lint/
  - The test containers are the official Docker Hub images `ubuntu:24.04` and `debian:13`, with
    `postfix` and `python3-venv` from their own package archives. These follow the tag, not a digest.
- **Pre-authorised actions.** None.
- **Decisions I expect to make without you.**
  1. The linter reports something new: I change the code. I silence a rule only where it is wrong for
     this role, on that one line, with the reason in the PR.
  2. CI behaves differently from the local run: I change the workflow or the test script, never what
     the role does.
  3. GitHub Actions turns out to be disabled for the repository: I park the switch for you and open
     the PR with CI marked as not run.

## What is there now

Verified on 2026-12-24 with ansible-core 2.21.3 in containers.

- The unchanged role works: on both systems with Postfix, and on Debian 13 with Exim and with no mail
  server. The alias resolves and a second run changes nothing. No OS change forces a new behaviour.
- `ansible-lint` 26.11.1 reports 13 failures: short module names, an unquoted file mode, lower-case
  names, a missing `changed_when`, the removed `categories` key, and layout.
- The handler runs `which newaliases && newaliases || true`. The `|| true` was added in 2015 so that a
  server without `newaliases` does not fail, but it hides every other failure too.
- `tests/test.yml` names the role `../../ansible-role-aliases`. In a checkout with any other folder
  name that is another copy of the role, or none.
- There is no CI.

## Design

**Role files**

- `tasks/main.yml`: `ansible.builtin.template`, mode `"0644"`, a capitalised task name.
- `handlers/main.yml`: the handler keeps the exact name `aliases_update`, with the linter's
  capital-letter rule silenced on that line. Playbooks can notify the name, and one that defines its own
  `aliases_update` replaces the role's. It runs `newaliases` when the command exists and does nothing
  when it does not; its exit code is the handler's. It always reports `changed`, as today.
- `meta/main.yml`: `galaxy_tags` in place of `categories`; `min_ansible_version: "2.21"`; platforms
  Ubuntu `noble` and Debian `trixie`. These are the versions the tests cover; Ansible does not enforce
  them. No `role_name` or `namespace`: the Galaxy name stays as it is, and the linter needs neither.
- `defaults/main.yml`: layout only. `templates/aliases.j2`: unchanged.
- `README.md`: the supported versions and the behaviour change.

**Checks**

- `tests/test.yml` uses the role as `aliases`, found through a committed link `tests/roles/aliases` to
  the repository root. It then tests its own checkout whatever the folder is called. Installing the
  role with `ansible-galaxy` with that link in it works.
- `tests/requirements.txt` holds the two Python pins; the lint job and the test script both read it.
- `.ansible-lint` sets the `production` profile, which includes its deprecation rules.
- The syntax check, the linter and `tests/run.sh` each have their own output read, and each fails on a
  `[DEPRECATION WARNING]`.
- `tests/run.sh` runs inside a fresh container with the repository mounted read-only. CI and a
  developer start it with the same `docker run` command.
- `.github/workflows/ci.yml` runs on `pull_request` and on pushes to `master`, with read-only
  permissions and actions pinned by commit. One job runs the syntax check and the linter, and fails on
  a non-zero exit or a deprecation warning from either; a second runs `tests/run.sh` on each image.

## Tests

`tests/run.sh` applies `tests/test.yml` in this order and stops at the first failure:

| Case | Passes when |
|---|---|
| No mail server installed | the play succeeds and `/etc/aliases` holds the default alias, mode 0644, root |
| Postfix installed, an alias changed | the play succeeds and Postfix's own lookup returns the new value |
| The same run again | it reports `changed=0` |
| `newaliases` made to fail, an alias changed | the play fails, in the handler |
| All output above | no `[DEPRECATION WARNING]` |

Revert check: restoring the old handler makes the fourth case fail; removing the handler makes the
second fail.

## Rejected

- **Keep `|| true`:** mail keeps going to the old address while the play reports success.
- **Molecule:** a further dependency with its own configuration for what one short script does.
- **`# noqa` on the old role path:** quiet, but the test still runs the wrong copy.
- **A renamed handler that listens to `aliases_update`:** a playbook's own `aliases_update` would then
  run beside the role's handler instead of replacing it (tried on 2.21.7).
- **Pinning an older `cryptography`** to silence ansible-core's own notice: a fifth pin, and one that
  holds back security fixes.
- **A matrix with ansible-core 2.22:** the scratch version passes its syntax check too, but 2.21 is
  the version asked for.

## Risks

- **A play that passed now fails** because `newaliases` was already failing on that server. That is
  the purpose; the README says so.
- **Unpinned parts move:** the images, their packages and the Python packages below the two pins. A
  break shows as a red CI run on a PR, never on a server.
- **Python's own notice.** ansible-core prints a `CryptographyDeprecationWarning` about its own SSH
  code when it runs with the newest `cryptography`. Every playbook prints it, whatever the role
  contains, and nothing in this repository can fix it.
