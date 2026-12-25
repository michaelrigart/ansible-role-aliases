Ansible aliases Role
====================

An ansible role for managing mail aliases

Requirements
------------

ansible-core 2.21 or later. The role is tested on Ubuntu 24.04 and Debian 13.

Role Variables
--------------

`aliases_list` is a list of dictionaries holding the user and the alias:

```yaml
aliases_list:
  - user: postmaster
    alias: root
```

Updating the alias database
---------------------------

When `/etc/aliases` changes, the `aliases_update` handler runs `newaliases`. The play fails when
`newaliases` fails; earlier versions of this role ignored that. A server without `newaliases` is skipped.

After such a failure, fix the cause and run `newaliases` on the server yourself. Running the play again
does not do it, because `/etc/aliases` no longer changes.

Example Playbook
-------------------------

```yaml
- hosts: servers
  roles:
     - { role: michaelrigart.aliases, become: true }
```

License
-------

GPLv3

Author Information
------------------

Michaël Rigart <michael@netronix.be>
