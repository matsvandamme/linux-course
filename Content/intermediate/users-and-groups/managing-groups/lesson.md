# Managing groups

Groups are how Linux shares access: give a directory to the group `devs`, and everyone in `devs` can use it. Creating a group is easy. Getting people into it without accidentally throwing them out of everything else, and understanding why their new access doesn't work *yet*, is what this lesson is about.

## Primary and supplementary groups

Every process carries one **primary group** (its GID) and a list of **supplementary groups**. New files get the primary group as their group owner; the supplementary groups only grant access. When you log in, the system builds that list from the databases: the GID in field 4 of your passwd line, plus every group in `/etc/group` that names you as a member.

## Creating and deleting groups

`groupadd` creates a group with the next free GID from the range in `/etc/login.defs`, or with a specific one using `-g`. `groupdel` removes it:

```console verify=output
$ sudo groupadd testers
$ getent group testers | cut -d: -f1,4
testers:
```

The member list, field 4, is empty. (`addgroup NAME` is the Debian front end that does the same.)

> [!NOTE]
> `groupdel` refuses to delete a group that is still some user's **primary** group. Change that user's primary group with `usermod -g` first, or delete the user.

## Adding members: the -a that matters

The account `dave` already belongs to `audio` and `video`. Suppose you want to add him to `plugdev` too. Watch what `usermod -G` does:

```console verify=output
$ id -nG dave
dave audio video
$ sudo usermod -G plugdev dave
$ id -nG dave
dave plugdev
```

dave lost `audio` and `video`. `-G` doesn't add groups, it **sets the complete list** of supplementary groups, removing the user from any group not named. On a real server, this is how an administrator removes someone from `sudo` while trying to give them access to a shared folder. The fix is `-a`, *append*, which only works together with `-G`:

```console verify=output
$ sudo usermod -aG audio,video dave
$ id -nG dave
dave audio video plugdev
```

> [!WARNING]
> Make a habit of typing `usermod -aG`, never `-G` on its own, unless you really mean to replace the whole list. And check with `id -nG user` afterwards.

`gpasswd` works from the group's side, one user at a time, so it can't drop other memberships by accident:

| Command | Effect |
|---|---|
| `gpasswd -a USER GROUP` | Add one member. |
| `gpasswd -d USER GROUP` | Remove one member. |
| `gpasswd -M u1,u2 GROUP` | Set the complete member list (the group-side equivalent of `-G`). |
| `gpasswd -A u1,u2 GROUP` | Set the group's administrators. |

```console verify=output
$ sudo gpasswd -a dave testers
Adding user dave to group testers
$ getent group testers | cut -d: -f1,4
testers:dave
$ sudo gpasswd -d dave testers
Removing user dave from group testers
```

::exercise[create-devs]

::exercise[keep-groups]

## Group administrators and /etc/gshadow

A group can have **administrators**: ordinary users who may add and remove its members with `gpasswd` without any `sudo`. They're stored in `/etc/gshadow`, the group counterpart of `/etc/shadow`, whose four fields are the name, the group password, the administrators and the members:

```console verify=output
$ sudo gpasswd -A dave testers
$ sudo getent gshadow testers
testers:!:dave:
```

The `!` means the group has no password. Group passwords let non-members join a group temporarily with `newgrp`, but several people would have to share one secret, so they're rarely used; leave them unset.

::exercise[group-admin]

## When does a new membership take effect?

Here's the part that confuses everyone. Group membership isn't looked up every time you open a file. The kernel stores the list of supplementary groups **in each process**, filled in when you log in, and child processes inherit it. Changing `/etc/group` doesn't touch processes that are already running.

To see it, start a long-running process as dave, then add him to a group:

```console verify=output
$ ( sudo -u dave sleep 120 >/dev/null 2>&1 & )
$ sudo gpasswd -a dave testers
Adding user dave to group testers
$ id -nG dave
dave audio video plugdev testers
$ ps -o supgrp= -u dave
audio,video,plugdev,dave
$ sudo -u dave id -nG
dave audio video plugdev testers
$ sudo pkill -u dave -x sleep
```

- `id -nG dave`, with a name, reads the **databases**, so it shows `testers` straight away.
- `ps` shows the groups of the **running** `sleep` process. It started before the change and never gets `testers`.
- `sudo -u dave id -nG` starts a **new** process, and `sudo` looks the groups up afresh, so it has `testers`.

The same applies to you. If an administrator adds you to a group, your current shell and everything started from it keep the old list: `id` without a name, which shows your own process, won't list the new group, while `id yourname` will. Log out and in again (in this app: `exit`, then reconnect) to get a session with the new list.

For a quick test without logging out, `newgrp GROUP` starts a new shell whose primary group is `GROUP`, and `sg GROUP -c 'command'` runs a single command that way. Both check the databases, so they see memberships added after you logged in:

```console verify=output
$ sudo -u dave id -gn
dave
$ sudo -u dave sg testers -c 'id -gn'
testers
```

## What you learned

- `groupadd` and `groupdel` create and remove groups; a user's primary group can't be deleted.
- `usermod -G` **replaces** the supplementary groups. `usermod -aG` and `gpasswd -a` add to them.
- `gpasswd -d` removes a member, and `gpasswd -A` names group administrators, who are stored in `/etc/gshadow`.
- Group lists belong to processes and are set at login. A new membership needs a new login session; `newgrp` and `sg` are the quick workarounds.
