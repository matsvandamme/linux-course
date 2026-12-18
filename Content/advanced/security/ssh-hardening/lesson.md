# Hardening SSH

An SSH server on the internet is probed by password-guessing bots within minutes of going online. Hardening it is mostly about three decisions: **who** may log in, **how** they prove who they are, and making sure the server actually runs the configuration you think it does. In this lesson you'll run your own `sshd` inside your container, harden it with a drop-in file, switch an account to key-only logins and restrict who may log in at all.

## Your own SSH server

Your container has the OpenSSH server installed but not running. There's no systemd here, so you start the daemon by hand. It needs its *privilege separation directory*, `/run/sshd`, which normally the service manager creates:

```bash
sudo mkdir -p /run/sshd
sudo /usr/sbin/sshd
```

The second command returns straight away: `sshd` forks into the background and writes its process ID to `/run/sshd.pid`. Test it from inside the container with `ssh localhost`. You'll practise on two accounts the lesson created, `sec-ops` and `sec-guest`, so your own `learner` account and its keys stay untouched.

## Where the configuration lives

`sshd` reads `/etc/ssh/sshd_config`. On Ubuntu, one of its first lines pulls in every file in a drop-in directory:

```console verify=output
$ grep -n -E '^(Include|KbdInteractiveAuthentication|UsePAM|X11Forwarding)' /etc/ssh/sshd_config
12:Include /etc/ssh/sshd_config.d/*.conf
71:KbdInteractiveAuthentication no
94:UsePAM yes
99:X11Forwarding yes
```

The files matching the glob are read in **lexical order** (`10-…` before `50-…`), at the place where the `Include` line stands. Drop-ins keep your changes separate from the file the package manages, so upgrades never ask you to merge them.

Now the rule that trips everyone up. sshd_config(5) says: *"Unless noted otherwise, for each keyword, the first obtained value will be used."* **The first value wins, not the last.** Because the `Include` sits near the top, drop-ins beat the main file, and among drop-ins the one that sorts first wins. You can watch it with a scratch file: `-f` reads a different configuration file, and `-T` prints the effective configuration (all keywords in lower case):

```console verify=output
$ cd ~/lessons/ssh-hardening
$ printf 'PasswordAuthentication no\nPasswordAuthentication yes\n' > demo.conf
$ sudo sshd -T -f demo.conf | grep '^passwordauthentication'
passwordauthentication no
$ rm demo.conf
```

A few keywords are the "otherwise" in that sentence: `AllowUsers`, for example, *appends* every occurrence to one list.

This container has a drop-in already, the kind Ubuntu's cloud images ship:

```console verify=output
$ ls /etc/ssh/sshd_config.d/
50-cloud-init.conf
$ cat /etc/ssh/sshd_config.d/50-cloud-init.conf
PasswordAuthentication yes
```

If you put `PasswordAuthentication no` in a file called `60-hardening.conf`, it would be read *after* this one and silently ignored.

## Reading the effective configuration: sshd -T and sshd -t

Never trust your reading of the files; ask `sshd` what it ends up with. `sshd -T` checks the configuration and prints every effective setting:

```console verify=output
$ sudo sshd -T | grep -E '^(permitrootlogin|pubkeyauthentication|passwordauthentication|maxauthtries) '
maxauthtries 6
permitrootlogin without-password
pubkeyauthentication yes
passwordauthentication yes
```

`without-password` is the old spelling of `prohibit-password`, the default: root may log in, but not with a password. `sshd -t` only tests: it prints nothing and exits 0 when all is well, and names the file and line when something is wrong:

```console verify=output exit=255
$ cd ~/lessons/ssh-hardening
$ printf 'PasswordAuthentcation no\n' > demo.conf
$ sudo sshd -t -f demo.conf
demo.conf: line 1: Bad configuration option: PasswordAuthentcation
demo.conf: terminating, 1 bad configuration options
```

Always run `sudo sshd -t` before restarting or reloading a remote server: a server that refuses to start is a locked door with you outside. With `-C`, `sshd -T` also applies `Match` blocks for a given connection, for example `sudo sshd -T -C user=sec-ops,host=peer,addr=172.18.0.2`.

> [!NOTE]
> Both `-t` and `-T` need `/run/sshd` to exist; without it they stop with `Missing privilege separation directory: /run/sshd`.

## The settings that matter

| Setting | Hardened value | Why |
|---|---|---|
| `PermitRootLogin` | `no` | Attackers always try `root`. Log in as yourself and use sudo, so the logs say who did what. |
| `PasswordAuthentication` | `no` | Passwords can be guessed; a private key can't. |
| `KbdInteractiveAuthentication` | `no` | Another route to a password prompt (via PAM). Ubuntu already sets it to `no`. |
| `PubkeyAuthentication` | `yes` | The default; keys become the only way in. |
| `MaxAuthTries` | `3` | Authentication attempts allowed per connection (default 6). Once half have failed, further failures are logged. |
| `AllowUsers` | `sec-ops` | Only the listed users may log in at all, whatever else is configured. |

> [!WARNING]
> On a real server, keep a second session open while you change SSH settings, and confirm a fresh login works before you close it.

::exercise[first-match-wins]

## Key-only logins

With key authentication, the client proves it holds a **private key** whose matching **public key** is listed in the account's `~/.ssh/authorized_keys`. The private key never leaves your machine. Create a pair, here without a passphrase (`-N ''`) because it's a practice key; for real keys, use a passphrase and `ssh-agent`:

```bash
ssh-keygen -t ed25519 -f ~/lessons/ssh-hardening/sec-ops_key -N ''
```

That writes `sec-ops_key` (private, mode 600) and `sec-ops_key.pub` (public). Normally you'd copy the public key to a server with `ssh-copy-id`, which logs in with a password once. Here you're root on the server, so install it directly, with the ownership and modes `sshd` insists on:

```bash
sudo install -d -m 700 -o sec-ops -g sec-ops /home/sec-ops/.ssh
sudo install -m 600 -o sec-ops -g sec-ops ~/lessons/ssh-hardening/sec-ops_key.pub /home/sec-ops/.ssh/authorized_keys
```

`sshd`'s `StrictModes` (on by default) ignores `authorized_keys` if the file, `~/.ssh` or the home directory is writable by anyone other than the owner. That's the most common reason a key "doesn't work".

Then log in with the key. `-i` chooses the key file, and `IdentitiesOnly=yes` stops `ssh` from offering other keys first:

```bash
ssh -i ~/lessons/ssh-hardening/sec-ops_key -o IdentitiesOnly=yes sec-ops@localhost
```

To prove passwords are really off, ask the server which methods it offers. `BatchMode=yes` forbids prompts, so `ssh` gives up and prints the server's list:

```bash
ssh -o BatchMode=yes -o PubkeyAuthentication=no sec-ops@localhost
```

A hardened server answers `sec-ops@localhost: Permission denied (publickey).` If the list still contains `password`, the running server hasn't picked up your drop-in.

::exercise[key-only-login]

## Reloading a running server

`sshd` reads its configuration only when it starts, or when it receives the **hangup signal**: on `SIGHUP` it re-executes itself with the same options and rereads the files. Existing sessions stay connected. Test first, then reload:

```bash
sudo sshd -t && sudo kill -HUP "$(cat /run/sshd.pid)"
```

On a normal Ubuntu server, `sudo systemctl reload ssh` does the same thing. A configuration that is correct on disk but was never loaded is the classic way to believe you're protected when you aren't.

`AllowUsers` takes user-name patterns, and `user@host` forms such as `sec-ops@172.18.*`. Whoever isn't listed is refused even with a valid key. Make sure *you* are on the list before you reload a remote server.

> [!TIP]
> You can also try your server from the other machine on this network. Run `ssh learner@peer` (password `learner`), then from the peer try `ssh sec-ops@linuxcourse`: you'll get the same `Permission denied (publickey)`, because the peer has no key for `sec-ops`.

::exercise[allow-users]

## What you learned

- Ubuntu's `sshd_config` includes `/etc/ssh/sshd_config.d/*.conf` near the top, and for most keywords the **first** value read wins.
- `sshd -t` tests the configuration and `sshd -T` prints the effective result, which is what really counts.
- Key-only logins: `PasswordAuthentication no`, a public key in `authorized_keys` with strict ownership and modes, and `PermitRootLogin no`.
- `AllowUsers` limits who may log in, and a running `sshd` only applies changes after a reload (`SIGHUP`).
