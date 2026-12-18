# sudo and sudoers

`sudo` lets a user run a command as root, or as another user, after proving who they are. Who may do what is decided by a policy file, **sudoers**. Written well, it gives each person exactly the commands their job needs. Written carelessly, it hands out root to anyone who can find the loophole. In this lesson you'll read Ubuntu's policy, write your own rules as drop-in files, and validate them before they can do harm.

## Ubuntu's policy

The main policy is `/etc/sudoers`. Ordinary users can't read it, and neither can you without `sudo`. Here it is without its comments:

```console verify=output
$ sudo grep -Ev '^(#|$)' /etc/sudoers | tr -s '\t' ' '
Defaults env_reset
Defaults mail_badpass
Defaults secure_path="/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin:/snap/bin"
Defaults use_pty
root ALL=(ALL:ALL) ALL
%admin ALL=(ALL) ALL
%sudo ALL=(ALL:ALL) ALL
@includedir /etc/sudoers.d
```

- The `Defaults` lines set options. `env_reset` starts commands with a minimal, clean environment instead of yours, `secure_path` replaces your `PATH` with a fixed, trusted one, `mail_badpass` reports wrong passwords to the administrator, and `use_pty` runs commands in their own pseudo-terminal.
- `root ALL=(ALL:ALL) ALL` lets root do anything, as anyone.
- `%sudo ALL=(ALL:ALL) ALL` gives the same to every member of the group `sudo`. A `%` marks a group name. This is how the first account on an Ubuntu machine becomes an administrator. `%admin` is the older group name from Ubuntu's early releases.
- `@includedir /etc/sudoers.d` reads every suitable file in that directory as if it were part of this file.

Your own rights come from one of those included files:

```console verify=output
$ sudo cat /etc/sudoers.d/learner
learner ALL=(ALL) NOPASSWD:ALL
```

That's everything, without a password: convenient for a private practice machine, and exactly what you shouldn't hand out on a shared server.

## The grammar of a rule

Every rule answers four questions:

```text
WHO   WHERE = (AS_WHOM)   WHAT
alice ALL   = (root)      /usr/sbin/nginx -t
```

| Part | Meaning |
|---|---|
| `alice` | Who the rule is for: a user, `%group`, or an alias. |
| `ALL` | On which hosts it applies. One sudoers file can be shared by many machines; `ALL` means any. |
| `(root)` | Whom the command may run as. `(ALL:ALL)` means any user and any group; leaving it out means root. |
| `/usr/sbin/nginx -t` | Which commands, as full paths, optionally with arguments. Several are separated by commas. |

A **tag** before the commands changes how they run. `NOPASSWD:` skips the password prompt, `PASSWD:` restores it, and `NOEXEC:` stops the command from starting other programs. Note the colon: it's part of the tag.

Long lists become readable with **aliases**, named in capitals. There are four kinds, `User_Alias`, `Runas_Alias`, `Host_Alias` and `Cmnd_Alias`:

```text
User_Alias  WEBTEAM = alice, bob
Cmnd_Alias  NGINX   = /usr/sbin/nginx -t, /usr/sbin/nginx -s reload
WEBTEAM ALL=(root) NOPASSWD: NGINX
```

When several rules match the same user and command, sudo uses the **last** one, not the most specific one, so put general rules first and exceptions after.

## Least privilege

The goal is to give each person the smallest set of commands that does the job. A few rules make that real:

- **Always use full paths.** `/usr/sbin/nginx`, never `nginx`, so a user can't put their own `nginx` earlier in their `PATH`.
- **Arguments matter.** A command listed *without* arguments may be run with *any* arguments: `/usr/sbin/nginx` allows `nginx -s stop` too. List the exact command lines, or write `""` as the arguments to allow none at all.
- **Beware of shell escapes.** Editors, pagers, `find`, `tar`, `less` and many other programs can start a shell. Allowing `sudo vim` is allowing a root shell. For editing files, allow `sudoedit FILE` instead: it edits a copy as the user and only writes the result back as root.
- **Don't subtract from ALL.** `ALL, !/usr/bin/bash` looks safe, but the user can copy `bash` to another name and run that. The sudoers manual itself calls such rules "advisory at best".
- **Prefer groups.** A rule for `%webteam` survives staff changes; you just change the group's members.

You can ask sudo what a user may do. `sudo -l -U USER` lists the rules; add a command and it answers yes or no for that exact command line, with exit status 0 or 1. You'll use this to test every rule you write.

::exercise[least-privilege]

## Drop-in files in /etc/sudoers.d

Never put your own rules in `/etc/sudoers`: package upgrades may want to replace it. Put each set of rules in its own file in `/etc/sudoers.d`, named after its purpose. sudo is picky about these files:

- They must belong to root and must not be writable by anyone else. The expected mode is `0440`, the same as `/etc/sudoers`.
- **Files whose names contain a dot, or end in `~`, are silently skipped.** This is deliberate, so that editor backups and package leftovers such as `rules.dpkg-old` never become policy by accident. It's also why `/etc/sudoers.d/README` says so.

The dot rule catches everybody once. Watch:

```console verify=output
$ echo 'dave ALL=(root) /usr/bin/id' | sudo tee /etc/sudoers.d/dave.conf >/dev/null
$ sudo -l -U dave
User dave is not allowed to run sudo on linuxcourse.
$ sudo visudo -c
/etc/sudoers: parsed OK
/etc/sudoers.d/README: parsed OK
/etc/sudoers.d/learner: parsed OK
```

No error anywhere: `visudo -c` doesn't even mention `dave.conf`, because sudo never reads it. Rename it, and the rule appears:

```console verify=output
$ sudo mv /etc/sudoers.d/dave.conf /etc/sudoers.d/dave
$ sudo -l -U dave
Matching Defaults entries for dave on linuxcourse:
    env_reset, mail_badpass, secure_path=/usr/local/sbin\:/usr/local/bin\:/usr/sbin\:/usr/bin\:/sbin\:/bin\:/snap/bin, use_pty

User dave may run the following commands on linuxcourse:
    (root) /usr/bin/id
$ sudo -l -U dave /usr/bin/id
/usr/bin/id
$ sudo rm /etc/sudoers.d/dave
```

::exercise[fix-dotted]

## Editing safely: visudo

A sudoers file is a security policy, so mistakes matter. `visudo` is the safe way to edit one: it locks the file against simultaneous edits, opens a temporary copy in your editor (`/usr/bin/editor`, which is `nano` on this system, or whatever `EDITOR` names), and refuses to install the copy if it contains a syntax error. To edit or create a drop-in:

```bash
sudo visudo -f /etc/sudoers.d/webadmin
```

`visudo` also checks files without editing them:

| Command | What it checks |
|---|---|
| `sudo visudo -c` | `/etc/sudoers` and everything it includes: syntax, and also ownership and permissions. |
| `visudo -cf FILE` | One file's syntax only. It doesn't need root if you can read the file, so you can check a draft before installing it. |

A careful workflow is to write a draft in your own directory, check it, then install it with the right owner and mode in one step:

```console verify=output exit=1
$ cd ~/lessons/sudoers
$ printf 'dave ALL=(root) NOPASSWD /usr/bin/du\n' > draft
$ visudo -cf draft
draft:1:37: syntax error
dave ALL=(root) NOPASSWD /usr/bin/du
                                    ^
```

The caret points just past `NOPASSWD`: the tag needs its colon. Once `visudo -cf` reports `parsed OK`, install it:

```bash
sudo install -m 0440 -o root -g root draft /etc/sudoers.d/du-for-dave
```

> [!NOTE]
> What if a broken file does get into `/etc/sudoers.d`? Since version 1.9.3 (Ubuntu 24.04 ships 1.9.15), sudo's `error_recovery` option is on by default: sudo prints the syntax error every time it runs and discards the broken part of the line, but keeps working. Earlier versions refused to run at all, which could leave a machine without any way to become root. Either way, check before you install, and finish with `sudo visudo -c`. Whichever way you create a drop-in, check that it ends up `440 root:root`, because `visudo -c` reports `bad permissions` for anything else.

::exercise[validate-draft]

## What you learned

- `/etc/sudoers` sets defaults, gives the `sudo` group full rights and includes `/etc/sudoers.d`, where your own rules belong.
- A rule reads `WHO WHERE=(AS_WHOM) WHAT`, with tags such as `NOPASSWD:` and aliases for long lists. The last matching rule wins.
- Least privilege: full paths, exact arguments, no programs that can start shells, and no subtracting from `ALL`.
- Drop-in names with a dot or ending in `~` are ignored without any warning, and files should be `0440 root:root`.
- `visudo -cf FILE` validates a draft, `sudo visudo -c` checks the whole policy, and `sudo -l -U USER [COMMAND]` shows what a user may really do.
