# SSH

SSH, the Secure Shell, is how you work on every Linux machine that isn't the one in front of you: servers, cloud instances, the Raspberry Pi in the cupboard. It gives you an encrypted connection, a shell or a single command on the other side, and the basis for copying files. In this lesson you log in to the `peer` container, first with a password and then with a key, and give it a short alias.

## Two kinds of keys

SSH uses public-key cryptography in both directions, and it helps to keep them apart:

- **Host keys** prove the *server's* identity to you. Every SSH server has a few key pairs in `/etc/ssh/ssh_host_*_key`, made when SSH was installed. Your client remembers the public half in `~/.ssh/known_hosts`.
- **User keys** prove *your* identity to the server, instead of a password. You keep the private half in `~/.ssh`, and the server lists the public halves it accepts in `~/.ssh/authorized_keys` in your home directory over there.

A private key never leaves its machine. The other side checks a signature made with it against the public key it already has.

## Host keys and known_hosts

Connect to the peer. The password for `learner` is `learner`:

```bash
ssh peer
```

The first time, ssh stops and asks:

```text
The authenticity of host 'peer (172.19.0.2)' can't be established.
ED25519 key fingerprint is SHA256:…
This key is not known by any other names.
Are you sure you want to continue connecting (yes/no/[fingerprint])?
```

(Your address and fingerprint differ.) ssh has never seen this server's host key, so it can't know whether it's talking to the real `peer` or to an impostor in between. This is called **TOFU**, *trust on first use*: if you answer `yes`, ssh prints `Warning: Permanently added 'peer' (ED25519) to the list of known hosts.`, stores the key in `~/.ssh/known_hosts`, and from then on checks it on every connection.

Answering `yes` blindly defeats the purpose. The right way is to compare the fingerprint with one you got from a trusted channel: the administrator runs `ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub` on the server (`-l` prints a key's fingerprint) and publishes the result, and you check that it matches. You can also paste that fingerprint instead of `yes`.

In this lab, the peer was built from the same image as your container, so its host keys are your container's own. `ssh-keyscan` fetches a server's public host key without logging in:

```console verify=output
$ diff <(ssh-keyscan -t ed25519 peer 2>/dev/null | cut -d' ' -f2,3) <(cut -d' ' -f1,2 /etc/ssh/ssh_host_ed25519_key.pub) && echo identical
identical
```

So the fingerprint of your own `/etc/ssh/ssh_host_ed25519_key.pub` is the one to expect from `peer`.

> [!LIMITATION]
> Real servers never share host keys: each one generates its own when it's installed. Two containers from one image share them here only because the keys were made when the image was built.

Once you're logged in, the prompt says `learner@peer`. Type `exit` to come back.

Ubuntu turns on `HashKnownHosts`, so the host names in `known_hosts` are stored as hashes (`|1|…`), and you can't read them. `ssh-keygen` searches and edits the file for you:

```bash
ssh-keygen -F peer
ssh-keygen -R peer
```

`-F` finds the entries for a host and `-R` removes them. You need `-R` when a server is legitimately reinstalled. Its new host key then triggers a loud warning:

```text
@    WARNING: REMOTE HOST IDENTIFICATION HAS CHANGED!     @
IT IS POSSIBLE THAT SOMEONE IS DOING SOMETHING NASTY!
…
Host key verification failed.
```

ssh refuses to connect. Don't just delete the old line: first find out *why* the key changed. If nobody reinstalled the server, someone may be intercepting your connection.

::exercise[trust-peer]

## Making a key pair

`ssh-keygen` creates a key pair. **Ed25519** is the modern choice: short keys, fast and secure, and the default type of OpenSSH 9.5 and later. Here's a throwaway pair, made without questions:

```console verify=output
$ ssh-keygen -q -t ed25519 -N '' -C demo -f /tmp/demo_key
$ stat -c '%a %n' /tmp/demo_key /tmp/demo_key.pub
600 /tmp/demo_key
644 /tmp/demo_key.pub
$ cut -d' ' -f1,3 /tmp/demo_key.pub
ssh-ed25519 demo
$ rm /tmp/demo_key /tmp/demo_key.pub
```

- `-t ed25519` chooses the key type, and `-C` sets the comment at the end of the public key, by default `user@host`.
- `-f` chooses the file. The private key gets that name and the public key gets `.pub` added. Without `-f`, ssh-keygen asks, and offers `~/.ssh/id_ed25519`, one of the names ssh tries automatically.
- `-N ''` sets an empty **passphrase**, and `-q` keeps it quiet. For your real key, leave both out and choose a passphrase when asked: it encrypts the private key on disk, so a stolen copy is useless.

The private key is mode `600`, readable by you alone. ssh refuses to use a private key that others can read, with a warning about an `UNPROTECTED PRIVATE KEY FILE`.

## Installing the public key: authorized_keys

To let your key in, its public half must be a line in `~/.ssh/authorized_keys` on the server. Each line is one key: optional **options**, then the key type, the base64-encoded key and a comment, for example:

```text
ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAA… learner@linuxcourse
from="10.0.0.0/8",no-port-forwarding ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAA… backup-job
```

The second line only accepts the key from addresses in `10.0.0.0/8` and forbids port forwarding with it.

`ssh-copy-id` does the installing for you: it logs in once with your password, creates `~/.ssh` and `authorized_keys` on the server if needed, and appends your public key:

```bash
ssh-copy-id peer
```

Without `-i`, it installs the keys loaded in your agent (more on that below) or, if there are none, your most recently changed `~/.ssh/id*.pub`. `-i ~/.ssh/id_ed25519.pub` names the key explicitly.

> [!WARNING]
> The SSH server is picky about permissions, on purpose. With `StrictModes yes`, the default, sshd ignores `authorized_keys` if that file, `~/.ssh` or your home directory on the server is writable by other users, because then someone else could have slipped in their own key. Keep `~/.ssh` at `700` and `authorized_keys` at `600`. The login then quietly falls back to a password, and `ssh -v peer` shows which keys were offered and refused.

::exercise[key-login]

## Running remote commands

Put a command after the host name, and ssh runs it on the server instead of starting a shell:

```bash
ssh peer hostname
ssh peer 'ls -ld ~ ~/.ssh ~/.ssh/authorized_keys'
```

The command line is passed to the remote shell, so quote anything you want expanded *there*: in the second line, the quotes stop your local shell from turning `~` into your own home directory first. Its exit status becomes ssh's exit status, which makes `ssh host command` easy to use in scripts. Two useful options:

- `-n` connects standard input to `/dev/null`, which you need when ssh runs inside a `while read` loop, so it doesn't swallow the loop's input;
- `-t` forces a terminal, for interactive programs such as `ssh -t peer top`.

## The agent

If your key has a passphrase, typing it for every connection gets old. **ssh-agent** keeps decrypted keys in memory and answers ssh's signature requests, so you unlock a key once per session:

```bash
eval "$(ssh-agent -s)"
ssh-add ~/.ssh/id_ed25519
ssh-add -l
```

`ssh-agent -s` prints the variables that tell ssh where the agent is (`SSH_AUTH_SOCK`), and `eval` sets them in your shell. `ssh-add` asks for the passphrase once and loads the key, and `ssh-add -l` lists the loaded keys. Desktop systems start an agent for you at login. `ssh -A` forwards your agent to the server, so you can hop on from there. Only use it with servers you trust, because their root user can use your agent while you're connected.

## ~/.ssh/config

Long command lines like `ssh -p 2222 -i ~/.ssh/work_key admin@build-17.example.com` belong in `~/.ssh/config`. The file is a list of `Host` blocks: a pattern, then the settings for every name that matches it:

```text
Host coursepeer
    HostName peer
    User learner
    IdentityFile ~/.ssh/id_ed25519

Host *.example.com
    User admin
    Port 2222
```

- `Host` is the name you type, and may contain `*` and `?` wildcards.
- `HostName` is the real host name or address to connect to.
- `User`, `Port` and `IdentityFile` replace `-l`/`user@`, `-p` and `-i`.

For each setting, **the first value found wins**, so put specific blocks first and general ones such as `Host *` at the end. The file must be writable by you alone (`chmod 600 ~/.ssh/config`), or ssh refuses to use it with `Bad owner or permissions`. `scp`, `sftp`, `rsync` and `git` all read it too.

`ssh -G name` prints the settings ssh would use for a name, without connecting, which is the quickest way to debug a config file:

```bash
ssh -G coursepeer | grep -E '^(hostname|user|port|identityfile) '
```

::exercise[config-alias]

> [!NOTE]
> Reset Lesson puts `~/.ssh` back exactly as it was when you first opened this lesson, and starts a fresh peer.

## What you learned

- Host keys prove the server's identity. `known_hosts` remembers them after the first connection (TOFU), so verify the fingerprint before you answer `yes`, and take a changed-key warning seriously.
- `ssh-keygen -t ed25519` makes a key pair, and the private key must stay readable by you alone.
- `ssh-copy-id` appends your public key to `~/.ssh/authorized_keys` on the server, and sshd's `StrictModes` ignores that file when others can write to it or to the directories above it.
- `ssh host command` runs a single command, and `ssh-agent` with `ssh-add` unlocks a key once per session.
- `Host` blocks in `~/.ssh/config` give hosts short names with their own users, ports and keys, and `ssh -G` shows the result.
