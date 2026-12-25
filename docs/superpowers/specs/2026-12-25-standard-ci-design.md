# One standard CI and Galaxy release for the 26 roles

**Status:** Implemented by the pull request from `feat/standard-ci-2`
**Sign-off:** Michael, 2026-12-25: "I follow your recommendation", asked to sign this spec including the
push of the public `v1.0.0` tag once in each of the 26 repositories
**Size:** about 3,800 lines of non-test code (added plus deleted) over 26 pull requests, about 150 per
role. It rests on the length of today's 26 workflows (1,300 lines, all replaced) and a draft of the new
one (85 lines). Most of it is the same file 26 times.

## Summary

- **Goal.** Every role has the same CI, and pushing a version tag publishes the role on Ansible Galaxy.
- **One workflow file,** copied into each role: lint, the role's tests on each system, one final check
  named `ci`, and publishing as a last job that runs only for a tag and only after `ci` passes.
- **No system or check is dropped.** hostname gains Debian 13.
- **The roles move to the Galaxy namespace `michaelrigart`** and start at `v1.0.0`. The old
  `MichaelRigart` pages must then be deleted, because an install would otherwise pick the old page.
- **The agents push the 26 `v1.0.0` tags,** each one after its merge. Each push publishes to the public.
- **Yours:** the Galaxy key, the merges, the rule that requires `ci`, and deleting the old pages.

## Mandate

- **Goal.** All 26 roles run the same CI workflow, and a version tag publishes a role on Ansible Galaxy
  in the namespace `michaelrigart`, starting at `v1.0.0`.
- **Done when.**
  1. `.github/workflows/ci.yml`, `tests/lint.sh` and `.ansible-lint` are identical on `main` in all 26
     roles, by the comparison under Checks. Allowed differences: the image list in erlang and git, and
     passenger-nginx's `skip_list: [role-name]`.
  2. `tests/requirements.txt` holds the versions under Dependencies in every role.
  3. Every system and check of today still runs, by the table each PR carries (Checks). hostname also
     runs on Debian 13.
  4. `ci` is green on `main` in all 26.
  5. The `publish` job for `v1.0.0` is green in all 26 (`v1.0.1` in aliases if decision 2 applies),
     with `namespace: michaelrigart` in each `meta/main.yml`.
  6. The command for the required check and the one for deleting the old pages are with Michael.
- **May touch.** The 26 repositories `michaelrigart/ansible-role-<name>` listed under Increments, on
  branches named `feat/standard-ci…`; in them the workflow, `tests/`, `.ansible-lint`, `meta/main.yml`,
  `README.md` and design records. The role's own behaviour (`tasks`, `handlers`, `templates`,
  `defaults`, `files`, `vars`) does not change. Also the queue notes this work replaces. Not
  interfaces, not borg, not the five dead roles, no forge settings.
- **Increments.** See Increments: one per role, in seven steps.
- **Dependencies.** CI only, all in use in these repositories today, each more than seven days old:
  `actions/checkout` v7.0.1 (`3d3c42e5aac5ba805825da76410c181273ba90b1`), `actions/setup-python` v7.1.0
  (`6d4fd22b20465ccc0f7354476588e8df7c9ca0e0`), and from PyPI `ansible-core` 2.21.7, `ansible-lint`
  26.11.1, `cryptography` 50.0.2 and, only where a role's tests need its collections, `ansible` 14.7.0.
  The test images stay the official ones of today.
- **Pre-authorised actions.** For each of the 26 repositories, once:
  `git -C <checkout> tag v1.0.0 <merge commit>`, then `git -C <checkout> push origin v1.0.0`. Only after
  its PR has merged and `ci` is green on that commit on `main`; for every role but aliases, only after
  the publish job of aliases was green. The key is in place by then: Michael's step 1 sets it before it
  merges aliases. The rollout line in this repository performs them all (Increments) and records each
  under `## Actions performed`.
- **Decisions I expect to make without you.**
  1. A test fails under the newer Ansible: I fix the test. If the role itself is at fault, I park that
     role for you with the cause.
  2. The first publish fails because of the workflow: I fix it in aliases through a PR before any other
     role copies it. The next tag, `v1.0.1`, is then yours to push, because this mandate covers only
     `v1.0.0`.
  3. A publish fails because of Galaxy or the network: I run that job again and do not touch the tag.
  4. A role's tests cannot run in the standard shape: I keep that role's difference inside its own
     `tests/run.sh`, never in `ci.yml`.
  5. A role is held up: it moves to a later step and the others go on.

## Increments

Each role is an increment with its own line, review and PR. Each merges on its own: it changes no other
role. The spec, one plan per step and the release log live here; every PR links to this file.

| Step | Roles | Why then |
|---|---|---|
| 1 | aliases | holds the canonical files; tagged first, which proves publishing |
| 2 | erlang, hostname | the most systems, and the only role tested on the runner alone |
| 3 | fail2ban, git, mariadb, mongodb, mount, openssh | the script already takes an image |
| 4 | postfix, postgresql, mysql, nginx, odoo, rabbitmq | the same, with extra cases |
| 5 | capistrano-setup, motd, php, users, hosts, redis | the script runs inside the container |
| 6 | apache, iptables, irssi, ntp, passenger-nginx | the test steps live in the workflow |
| 7 | the rollout line's own PR here | the release log and this spec's final status |

The line `feat/standard-ci` does step 1. After its merge it opens `feat/standard-ci-2` here, the
rollout line, which tags aliases, opens the role lines of steps 2 to 6 step by step, tags each role
after its merge and finishes with step 7. Role lines never tag.

## Design

### The workflow

`ci.yml` runs on pull requests, on pushes to `main` and on tags `v[0-9]+.[0-9]+.[0-9]+`, with
`contents: read`, on `ubuntu-24.04`, each job with a time limit. No role adds a step to it.

- **`lint`** installs `tests/requirements.txt` on Python 3.13 and runs `tests/lint.sh`.
- **`role`** does the same per image, with `tests/run.sh "$IMAGE"`. A failing image stops no other.
- **`ci`** always runs and is green only when both are. One rule fits all roles, whatever their images.
- **`publish`** runs only for a tag, after `ci`.

```yaml
  ci:
    if: always()
    needs: [lint, role]
    steps:
      - run: test "$RESULTS" = "success success"
        env:
          RESULTS: ${{ join(needs.*.result, ' ') }}

  publish:
    if: github.ref_type == 'tag'
    needs: ci
    steps:
      # checkout, Python and requirements as in lint
      - run: >-
          ansible-galaxy role import --branch "$GITHUB_REF_NAME"
          "$GITHUB_REPOSITORY_OWNER" "${GITHUB_REPOSITORY#*/}"
        env:
          ANSIBLE_GALAXY_SERVER_LIST: galaxy
          ANSIBLE_GALAXY_SERVER_GALAXY_URL: https://galaxy.ansible.com/
          ANSIBLE_GALAXY_SERVER_GALAXY_TOKEN: ${{ secrets.GALAXY_API_KEY }}
```

The key reaches only that one step, through the environment and not the command line. The import waits
for Galaxy and fails when Galaxy reports a failure. Pull requests from forks get no secrets.

### The contract in `tests/`

- **`tests/run.sh <image>`** runs on the host and does everything the role checks for that image. What
  must run inside the container goes in `tests/cases.sh`.
- **`tests/lint.sh`** checks the syntax of every playbook in `tests/` and runs `ansible-lint`. A
  deprecation warning fails it. It is the same file everywhere.
- **`.ansible-lint`** is `profile: production`, `strict: true`, `offline: true`.
- **`tests/requirements.txt`** pins the same versions everywhere. Roles that need only ansible-core keep
  installing only that, so they keep proving it.

### What stays special, inside `tests/run.sh`

| Role | Kept |
|---|---|
| erlang | also `almalinux:9` and `:10`; the extra-repository case runs in the `debian:13` job |
| git | also `almalinux:9`, `almalinux:10` and `fedora:44` |
| hostname, ntp | a container with systemd on both systems, instead of the runner itself |
| nginx | both scenarios run for each image |
| mysql | removes the runner's AppArmor profile first, only in GitHub Actions |
| apache, iptables, irssi | container options and playbooks move from the workflow to the script |
| hosts, redis, passenger-nginx | their network, capabilities and SSH server, as now |
| rabbitmq | keeps its second workflow `opt-in.yml` for the optional features, on its path filter |

### Galaxy

This rests on the source of Galaxy's server (`ansible/galaxy_ng` at `04335c3`), not on a trial.

- **Namespace.** Galaxy treats `MichaelRigart` and `michaelrigart` as two namespaces, both under
  Michael's account. `namespace: michaelrigart` in `meta/main.yml` decides where a role lands: 12 roles
  have it, 14 get it. README examples use the lower-case name.
- **Names** stay: `role_name`, or else the repository name without `ansible-role-`. capistrano-setup
  gets a description under 255 characters, because Galaxy refuses the current one.
- **The old pages.** Galaxy's install lookup ignores case and returns the oldest match first. While both
  pages exist, an install under either name uses the old page, which has no versions. Once it is
  deleted, both spellings find the new one, so existing requirements files keep working. This is why
  the deletion comes after the last release and not before.
  interfaces stays under `MichaelRigart` and is found under both spellings.
- **Replaced queue items.** The releases replace the manual imports of hosts, apache and mongodb, and
  step 2 settles Debian 13 for hostname. At sign-off those four queue notes point here.

## Michael's steps

Each command comes ready to paste when it is due, with `roles` filled in for all 26.

1. Set the key and merge aliases, in one command. The agents cannot see whether a secret is set, so
   nothing merges unless all 26 are. `read` does not show the key:
   ```zsh
   set_key() { for r in $roles; do
     print -rn -- "$KEY" | gh secret set GALAXY_API_KEY -R michaelrigart/ansible-role-$r || return 1
   done }
   read -rs "KEY?Galaxy API key: " && [[ -n $KEY ]] && set_key && <merge aliases>; unset KEY
   ```
   If the key is a new one, interfaces needs it too: Galaxy probably cancels the old one (not verified).
2. Merge steps 2 to 7: one command per step, each PR pinned to its reviewed head.
3. After step 6, require `ci` on `main`, without a bypass: one loop of
   `gh api repos/michaelrigart/ansible-role-$r/rulesets --input <file>`. The file adds a ruleset
   `require-ci` on the default branch with the check `ci` from GitHub Actions (app 15368). The two
   rulesets of today stay.
4. After all 26 publish jobs are green, delete the old pages, with the key in the environment as in the
   workflow: `ansible-galaxy role delete MichaelRigart ansible-role-$r`. This cannot be undone and loses
   their download counts. Galaxy matches the namespace in its exact case here, so the new pages stay.
   To be sure, aliases goes alone, and the other 25 only once `michaelrigart.aliases` is still there.

## Checks

- **Same files.** For each canonical file, `git show origin/main:<file> | git hash-object --stdin` over
  the 26 roles prints one id, apart from the allowed differences.
- **Nothing dropped.** Each PR has a table: every system and check of the old workflow, and where it runs
  now. The review compares it with the old workflow.
- **The scripts can fail.** In every role whose test entry point changes, one assertion is broken on
  purpose and `tests/run.sh` must exit non-zero, before it is restored.
- **`ci` can fail.** On the open aliases PR a failing commit must turn `ci` red. The branch then goes
  back to the reviewed head.
- **Publishing, without publishing.** Against a local stand-in for Galaxy the publish command sends the
  owner, repository, tag and key, prints no key, exits 0 on success and 1 on a failed import. Tried on
  2026-12-25; repeated with the final file before the first tag.
- **Metadata.** Galaxy's own importer (0.4.45, in scratch, not a dependency) accepts each role before its
  tag.

## Approaches

- **One file copied into each role (chosen).** The cost: a later change is 26 PRs again.
- **A shared reusable workflow in its own repository.** Rejected by Michael as too complex.
- **A separate publish workflow, as interfaces has.** Rejected: it repeats the checks or skips them.
- **A script that syncs the files.** Rejected: a tool to maintain for three files that rarely change.

## Risks

- **A tag is public and lasting.** aliases goes first, and a tag is never moved or deleted.
- **systemd in containers** is not proven in GitHub Actions for hostname, or for ntp on Ubuntu. That is
  why hostname is in step 2.
- **Anyone who can push can publish,** the agents' token included. interfaces already works that way.
- **No bypass on `ci`.** A package server outage blocks merging until it is over or Michael disables the
  rule. The images follow their tags, so a new one can break a role on its own.
- **The agents cannot open Galaxy.** The evidence for a release is its green publish job, and Michael's
  look at the pages before he deletes the old ones.

## Decisions made without you

1. **The role lines run in parallel, not step by step.**
   - *What came up.* On 2026-12-25 the driver session opened the lines of the other 25 roles at once. By
     its message, you asked for that. Under Increments, this line would open them per step.
   - *Options.* Keep the lines and hold their PRs, or drop them and open them again per step.
   - *Taken.* Keep them. Each role line writes its plan in its own repository. No role PR merges before
     the publish job of aliases is green, and then only when its shared files equal those of the aliases
     tag that was published. A fix made in aliases after a failed publish therefore goes into every open
     role PR first, with a new review of its head.
     Steps 2 to 6 are no longer an order: a role merges when it is ready. In Michael's steps this
     changes two moments. The merge commands of step 2 come per group of ready PRs. The rule of step 3
     is due only after the PRs of all 26 roles have merged, because a repository without the new
     workflow has no `ci` and could merge nothing.
     The rollout line opens no role line. It still pushes every tag, under the conditions of the
     mandate, which do not change.
   - *What it costs.* hostname no longer proves systemd in a container before ntp needs it.
   - *To reverse.* Close the role lines without an open PR and have this line open them per step.
2. **Roles that were linted without a profile keep the rules that `production` leaves out.**
   - *What came up.* The profile in the shared `.ansible-lint` switches off five default rules: `args`,
     `complexity`, `event-query`, `loop-var-prefix` and `run-once`. Twelve roles ran them until now:
     apache, fail2ban, git, iptables, mariadb, mongodb, nginx, openssh, php, postgresql, rabbitmq and
     users. The same file everywhere and "no check is dropped" cannot both hold there. git and iptables
     already kept the rules in `tests/run.sh`; rabbitmq gave them up.
   - *Options.* Give the rules up; add them to the shared `.ansible-lint`; or run them from those roles'
     own `tests/run.sh`.
   - *Taken.* The third, as decision 4 of the mandate words it for a role's difference. In these twelve,
     `tests/run.sh` runs the role's old `ansible-lint` command, offline and with
     `--config-file /dev/null`, for at least `debian:13`. A finding there fails the job. An old
     `--strict` stays; apache, openssh and postgresql had none and do not get it here. None of the twelve
     had other lint settings. None of them gets its tag without this command.
     In the eight whose old CI also failed on a deprecation warning in the linter's output (apache,
     mongodb, nginx, openssh, php, postgresql, rabbitmq and users), that holds for this run too: with
     `ANSIBLE_DEPRECATION_WARNINGS=true` and the pattern of `tests/lint.sh`, a match fails the job. The
     exceptions postgresql and rabbitmq had stay, for this run only. `set -e` does not stop on a negated
     `! grep`, so the script tests for a match with `if`.
   - *Why.* Giving them up breaks what you signed. The shared file is already published with aliases and
     merged in hostname, so changing it means two more pull requests and new reviews of all the others.
   - *What is no loss.* rabbitmq's old script failed on any line with `deprecat`, whatever printed it. The
     shared pattern matches the deprecation warnings of Ansible and Python, which is the check the Design
     section names.
   - *To reverse.* Remove that step from the twelve `tests/run.sh` files.

## Actions performed

The tag and its push, as the mandate words them, once per role. Times are UTC.

| Role | Merge commit | Started | Outcome |
|---|---|---|---|
| aliases | `ae488876de477997e59debc41ff2ded285590483` | 2026-12-25 02:20 | published 02:22, run 51708550640 |
| hostname | `5378a6581d069d8731c0eedfa178bd946867af4a` | 2026-12-25 02:30 | published 02:34, run 51709887505 |
| redis | `87a686edb04a1ca2b08bfc0f0d610516a261e96b` | 2026-12-25 10:54 | published 10:58, run 51773698092 |
| users | `599b3ee0316e27c4ee375e76ce1464cd5a697b51` | 2026-12-25 10:59 | published 11:02, run 51774352674 |
| postfix | `62310f94cbd91eaeaeafe5cb42bcedc5fc4af81f` | 2026-12-25 11:02 | published 11:06, run 51774772967 |
| postgresql | `5779224f8dd80d60a861cc3ff2dc977e03e8f82b` | 2026-12-25 11:06 | published 11:11, run 51775303456 |
| rabbitmq | `22b087a76f64bfe54a355a3ea34318b88fc909a6` | 2026-12-25 11:12 | published 11:19, run 51775956525 |
| php | `2e19502051d4f7f1f8baae26687d990179208ed4` | 2026-12-25 11:19 | published 11:25, run 51776867223 |
| ntp | `ec2ebcef1b2bbbc03027cbeea86b3f37af190773` | 2026-12-25 11:25 | published 11:27, run 51777601899 |
| passenger-nginx | `0ddb40842e117bdfb7cd6857b57dfeb6793e9e5a` | 2026-12-25 11:28 | published 11:31, run 51777908445 |
| nginx | `12a4c2a8b73575747c29b1d6fba8a387784209b8` | 2026-12-25 11:31 | published 11:36, run 51778360168 |
| irssi | `c734d56315a36a63f4078f83d052972a9199140f` | 2026-12-25 11:36 | published 11:39, run 51778980052 |
| iptables | `2183b8e2f841cc3f1f5b624570c9b435ba12b9f2` | 2026-12-25 11:39 | published 11:43, run 51779290612 |
| capistrano-setup | `8c54f3d6c5fca9b71c0e2cbf9f9868e7c329d7e3` | 2026-12-25 11:44 | published 11:47, run 51779835995 |
| hosts | `05ce59c363854159ac9adb09c1ce376854ec5fbf` | 2026-12-25 11:47 | published 11:49, run 51780220542 |
| erlang | `94d7d4e8396528462a0763daef976e7844ad4a0b` | 2026-12-25 11:49 | published 11:54, run 51780488126 |
| fail2ban | `7d053b0e428400fa275b9a8c469a68cb4979d3aa` | 2026-12-25 11:54 | published 11:58, run 51781055150 |
| motd | `a153a7aad99c6b3620678dd06de64173a432ac8d` | 2026-12-25 11:58 | published 12:00, run 51781505938 |
| mount | `c15cd8284bd47ed606740ce78ba93e306f739b73` | 2026-12-25 12:01 | published 12:04, run 51781805819 |
| mysql | `aaf0c2f93f489b45a0057e99b2e213e51835ae8a` | 2026-12-25 12:05 | published 12:12, run 51782302136 |
| apache | `83a001c64697681422f08bebfb8f38a5a9dc8a5b` | 2026-12-25 12:13 | published 12:24, run 51783318700 |
| git | `4e4c4eb02518002a5311428834bb6e4dce5feefe` | 2026-12-25 12:25 | published 12:28, run 51784781953 |
| mongodb | `90e71045293174e7f4ff3fad106d2c4840c9d47d` | 2026-12-25 12:28 | published 12:40, run 51785207077 |
| openssh | `f2cadff06e84d5112d2b0cf7d56c27be99639fc4` | 2026-12-25 12:41 | published 12:46, run 51786708504 |
| mariadb | `cbfd85c6047e4a4207e13c51f481240e928124e5` | 2026-12-25 12:46 | published 12:50, run 51787358551 |
| odoo | `f7b7fd8a147fcdf7b1f255c3091eb14eccba5bcb` | 2026-12-25 12:51 | published 12:57, run 51787924329 |
