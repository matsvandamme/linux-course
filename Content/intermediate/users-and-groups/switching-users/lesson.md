# Switching users

Sometimes you need to *be* someone else for a while: test what a colleague can see, fix files as the user who owns them, or work as root. Linux has two tools for this, `su` and `sudo`. They look alike but check different passwords, and each can start two quite different kinds of shell. This lesson sorts out which is which.

## su: become another user with their password

`su` (*substitute user*) starts a shell as another user, after asking for **that user's** password. The practice account `alice` has the password `wonderland`:

```bash
su - alice
whoami
exit
```

`whoami` answers `alice`, and `exit` (or Control-D) ends her shell and returns you to your own. Without a name, `su` means `su root`. On Ubuntu that fails, because root's password field is `*`: there's no root password to type. Ubuntu deliberately gives administrators `sudo` instead.

Two details are worth knowing:

- A wrong password produces `su: Authentication failure` after a delay of a few seconds, which slows down anyone trying to guess.
- root doesn't need anyone's password: the first line of `/etc/pam.d/su`, `auth sufficient pam_rootok.so`, accepts root straight away. That's why `sudo su - alice` works without alice's password, and why this lesson's examples can use it.

::exercise[file-as-alice]

## su versus su -

Plain `su alice` and `su - alice` (also written `su -l` or `su --login`) start different kinds of shell. Compare where they leave you:

```console verify=output
$ sudo su alice -c 'echo $HOME $PWD'
/home/alice /home/learner
$ sudo su - alice -c 'echo $HOME $PWD'
/home/alice /home/alice
```

The single quotes matter: they stop *your* shell from expanding `$HOME` and `$PWD`, so alice's shell does it. According to the `su` manual:

- **`su alice`** keeps your current directory and most of your environment. It only sets `HOME` and `SHELL`, plus `USER` and `LOGNAME` because the target isn't root. You end up as alice, standing in your own directory, with your own variables. That mix causes surprises.
- **`su - alice`** simulates a real login: it clears the environment (except `TERM`), sets `HOME`, `SHELL`, `USER`, `LOGNAME` and `PATH` afresh, changes to alice's home directory, and starts her shell as a **login shell**.

The `su` manual itself recommends always using the login form.

## Login and non-login shells

A **login shell** is the first shell of a session, the one you get when you log in. bash marks it by starting with a `-` in front of its name, and it reports it with `shopt login_shell`:

```console verify=output
$ sudo su - alice -c 'echo $0'
-bash
$ sudo su alice -c 'echo $0'
bash
```

The difference decides which startup files bash reads:

| Shell | Reads |
|---|---|
| Login shell | `/etc/profile`, then the first of `~/.bash_profile`, `~/.bash_login` and `~/.profile` that exists. |
| Interactive non-login shell | `/etc/bash.bashrc`, then `~/.bashrc`. |

On Ubuntu, the default `~/.profile` also reads `~/.bashrc`, so a login shell gets both. A non-login shell, such as the one plain `su` starts, never runs `~/.profile`. So anything a user sets up there, such as extra `PATH` entries, is missing. That's a common reason for "it works when I log in, but not after `su`".

::exercise[login-shell]

## sudo -u: run as another user with your own password

`sudo` asks for **your** password, if it asks at all, and then checks the sudoers policy, which you met in the previous lesson. `-u` chooses the target user; without it, the target is root:

```console verify=output
$ whoami
learner
$ sudo whoami
root
$ sudo -u alice whoami
alice
```

Because sudo never needs the target's password and doesn't care about the target's login shell, it can also run commands as **service accounts** that nobody can log in as. `su` can't:

```console verify=output exit=1
$ sudo -u www-data whoami
www-data
$ sudo su www-data -c whoami
This account is currently not available.
```

`www-data`'s shell is `/usr/sbin/nologin`, so `su` starts that, and it refuses. `sudo -u` runs the command directly.

> [!WARNING]
> Your own shell expands variables **before** sudo even starts. `sudo -u alice echo $HOME` prints `/home/learner`, because `$HOME` was replaced by your home directory while you typed it. Wrap such commands in `bash -c '…'` with single quotes, as the examples above do.

::exercise[service-account]

## sudo -i and sudo -s: shells through sudo

sudo can also give you a shell, in the same two flavours as `su`:

| Command | Shell | Directory | Environment |
|---|---|---|---|
| `sudo -i` | root's **login** shell | `/root` | Reset, as at a real login. |
| `sudo -s` | a non-login shell | unchanged | sudo's cleaned environment, with `HOME` set to root's. |
| `sudo -iu alice` | alice's login shell | `/home/alice` | Reset, as at a real login. |
| `sudo -u alice -s` | a non-login shell as alice | unchanged | sudo's cleaned environment. |

```console verify=output
$ sudo -i bash -c 'echo $USER $HOME $PWD'
root /root /root
$ sudo -s bash -c 'echo $USER $HOME $PWD'
root /root /home/learner
$ sudo -iu alice bash -c 'echo $USER $PWD'
alice /home/alice
```

Even the non-login variants don't keep your variables: sudo's `env_reset` default throws away almost everything you exported. Ask for a variable explicitly with `--preserve-env=NAME` if a command really needs it:

```console verify=output
$ export COLOUR=green
$ sudo -u alice bash -c 'echo "colour: ${COLOUR:-unset}"'
colour: unset
$ sudo --preserve-env=COLOUR -u alice bash -c 'echo "colour: ${COLOUR:-unset}"'
colour: green
```

## Which one should I use?

- To run **one command** as root: `sudo command`. It's logged, it's limited by the sudoers policy, and nobody shares a root password.
- To work as root for a while: `sudo -i`, and `exit` as soon as you're done.
- To act as another user: `sudo -iu user` for a clean login session, or `sudo -u user command` for a single command.
- `su - user` when you know that user's password, for example to test their account exactly as they'd see it. Avoid plain `su` without the `-`.

## What you learned

- `su` asks for the **target** user's password; `sudo` asks for **yours** and checks the sudoers policy. root needs no password for `su` because of `pam_rootok`.
- `su -`, `sudo -i` and `sudo -iu user` start **login shells**: clean environment, the target's home directory, and `~/.profile` runs. Plain `su` and `sudo -s` don't.
- A login shell's name starts with `-`; it reads `/etc/profile` and `~/.profile`, while a non-login shell reads only the `bashrc` files.
- `sudo -u` also works for accounts with a `nologin` shell, where `su` fails.
