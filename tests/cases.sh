#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
export DEBIAN_FRONTEND=noninteractive ANSIBLE_DEPRECATION_WARNINGS=true
log=/tmp/ansible.log

fail() {
  echo "FAIL: $1" >&2
  exit 1
}

apply() {
  /tmp/venv/bin/ansible-playbook -i tests/inventory -c local tests/test.yml "$@" 2>&1 | tee -a "$log"
}

aliases() {
  printf '{"aliases_list": [{"user": "postmaster", "alias": "%s"}, {"user": "webmaster", "alias": "root, admin@example.com"}]}' "$1"
}

lookup() {
  postalias -q "$1" "$(postconf -h alias_database)"
}

apt-get -qq update
apt-get -qq install -y --no-install-recommends python3-venv >/dev/null
python3 -m venv /tmp/venv
/tmp/venv/bin/pip -q install -c tests/requirements.txt ansible-core

apply || fail "the play failed without a mail server"
[ "$(cat /etc/aliases)" = "postmaster: root" ] || fail "/etc/aliases does not hold the default alias"
[ "$(stat -c '%a %U %G' /etc/aliases)" = "644 root root" ] || fail "/etc/aliases has the wrong mode or owner"

apt-get -qq install -y --no-install-recommends postfix >/dev/null
apply -e "$(aliases first)" || fail "the play failed with Postfix"
[ "$(lookup postmaster)" = "first" ] || fail "Postfix does not see the changed alias"
[ "$(lookup webmaster)" = "root, admin@example.com" ] || fail "Postfix does not see both recipients"

second_run=$(apply -e "$(aliases first)") || fail "the second run failed"
echo "$second_run"
grep -q 'changed=0 ' <<<"$second_run" || fail "the second run changed something"

postconf -e alias_database=hash:/nonexistent/aliases
if broken=$(apply -e "$(aliases second)"); then
  fail "the play passed although newaliases failed"
fi
echo "$broken"
grep -q 'RUNNING HANDLER' <<<"$broken" || fail "the play failed before it reached the handler"

if grep -q '\[DEPRECATION WARNING\]' "$log"; then
  fail "Ansible printed a deprecation warning"
fi
echo PASS
