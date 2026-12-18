# Passwords, aging and PAM

A password policy answers three questions: how passwords are stored, how long they stay valid, and what counts as a good one. On Ubuntu, the answers are spread over `/etc/shadow`, `/etc/login.defs` and the PAM configuration in `/etc/pam.d`. In this lesson you'll take a password hash apart, set ageing rules with `chage`, read a PAM stack line by line, and enforce password quality with `pam_pwquality`.

## Anatomy of a password hash

Linux never stores your password. It stores a **hash**: the output of a one-way function that's easy to compute and practically impossible to reverse. At login, the system hashes what you typed in the same way and compares the results.

A modern hash in field 2 of `/etc/shadow` has the form `$id$parameters$salt$hash`. The `id` names the algorithm:

| Prefix | Algorithm |
|---|---|
| `$y$` | yescrypt, the default on Ubuntu 24.04 |
| `$6$` | SHA-512-crypt, the previous default |
| `$5$` | SHA-256-crypt |
| `$2b$` | bcrypt |
| `$1$` | MD5-crypt, obsolete and unsafe |

The **salt** is a random string chosen when the password is set. It makes the same password hash differently for every account, so an attacker can't precompute one table of common passwords and look all users up in it. You can see the effect with `mkpasswd`, which hashes a password with a salt you choose (`-S`):

```console verify=output
$ mkpasswd -m sha-512 -S abcdefgh learner
$6$abcdefgh$i3cgtwZoHr54ooW7d83k7gj6bRwAF2/Z0Wa1a0LEHvQJ/KVtZI4bDT3eAtQxnS945LpgDFs3IPD8FDXDNo6kQ.
$ mkpasswd -m sha-512 -S abcdefgh learner
$6$abcdefgh$i3cgtwZoHr54ooW7d83k7gj6bRwAF2/Z0Wa1a0LEHvQJ/KVtZI4bDT3eAtQxnS945LpgDFs3IPD8FDXDNo6kQ.
$ mkpasswd -m sha-512 -S ijklmnop learner
$6$ijklmnop$ftj1qbtSWNKtw6XI84o1HkPYW/Khz7kcJubsGGzThvwlzUxgwtt4waALEpMUyPWNT8vYxJrMWDOXXtichTU5u.
```

Same password and salt, same hash; a different salt, a completely different hash. yescrypt goes further than SHA-512: it's deliberately slow and needs a lot of memory, which makes guessing millions of passwords per second expensive. In `$y$j9T$…`, the `j9T` encodes those cost parameters.

## Who chooses the algorithm?

Look at `/etc/login.defs` and you'll find a surprise:

```console verify=output
$ grep '^ENCRYPT_METHOD' /etc/login.defs
ENCRYPT_METHOD SHA512
```

Yet your own hash starts with `$y$`. The reason is that `passwd`, and `chpasswd` by default, don't hash passwords themselves: they hand the job to **PAM**, and Ubuntu's PAM configuration asks for yescrypt. The `login.defs` manual says as much: `ENCRYPT_METHOD` only affects tools that hash on their own, such as group passwords or `chpasswd` when you name a method with `-c`:

```console verify=output
$ echo 'dave:a-long-practice-passphrase' | sudo chpasswd -c SHA512
$ sudo getent shadow dave | cut -d: -f2 | cut -c1-3
$6$
$ echo 'dave:a-long-practice-passphrase' | sudo chpasswd
$ sudo getent shadow dave | cut -d: -f2 | cut -c1-7
$y$j9T$
```

## Password ageing with chage

Fields 3 to 8 of a shadow line control how long a password lives. `chage` (*change age*) sets them, with one option per field:

| Option | Shadow field | Meaning |
|---|---|---|
| `-d DAY` | 3, last change | `0` forces a change at the next login. |
| `-m DAYS` | 4, minimum age | Days before the password may be changed again. Stops users cycling straight back to an old password. |
| `-M DAYS` | 5, maximum age | Days until a change is required. |
| `-W DAYS` | 6, warning | Days of warnings before the maximum is reached. |
| `-I DAYS` | 7, inactivity | Days after expiry during which a login is still allowed, but only to change the password. |
| `-E DATE` | 8, account expiry | The day the whole account stops working, as `YYYY-MM-DD`. `-1` removes it. |

New accounts get their values from `/etc/login.defs` when they're created:

```console verify=output
$ awk '$1 ~ /^PASS_(MAX|MIN|WARN)_(DAYS|AGE)$/ { print $1, $2 }' /etc/login.defs
PASS_MAX_DAYS 99999
PASS_MIN_DAYS 0
PASS_WARN_AGE 7
```

Ubuntu's defaults effectively switch ageing off. `useradd` copies these numbers into each new shadow line, so editing `login.defs` later changes nothing for existing accounts; use `chage` for those. Here's a stricter policy for `dave`:

```console verify=output
$ sudo chage -m 2 -M 60 -W 10 dave
$ sudo getent shadow dave | cut -d: -f1,4-
dave:2:60:10:::
$ sudo chage -l dave | tail -n 3 | tr -s '\t' ' '
Minimum number of days between password change : 2
Maximum number of days between password change : 60
Number of days of warning before password expires : 10
```

`chage -l` also shows the dates these numbers lead to, which is why only its last three lines are shown here. Anyone may run `chage -l` on their own account to see when their password expires.

> [!NOTE]
> Forced regular password changes are no longer considered good practice for people: current guidance such as NIST SP 800-63B recommends long passwords that change only when there's a sign of compromise. Ageing remains useful for temporary accounts, and to force a change after an administrator has set a password.

::exercise[ageing-alice]

`chage -d 0 USER` (or `passwd -e USER`) is how you give someone a temporary password: they can log in with it once, and are then made to choose their own.

::exercise[force-change]

## PAM: pluggable authentication

`login`, `su`, `sudo`, `sshd` and `passwd` don't implement passwords themselves. They call **PAM**, the Pluggable Authentication Modules library, which reads the program's file in `/etc/pam.d` and runs the modules listed there. Every line has the form `type control module [arguments]`, and the type sorts lines into four **stacks**:

| Type | Question it answers |
|---|---|
| `auth` | Is this really the user? Usually: ask for a password and check it. |
| `account` | May this user log in now? Expired accounts and passwords are refused here. |
| `password` | How is the password changed, and is the new one acceptable? |
| `session` | What has to happen around the session: limits, environment, logging. |

The **control** decides what a module's result means for the stack:

| Control | On success | On failure |
|---|---|---|
| `required` | Continue. | Remember the failure, run the rest, then fail. |
| `requisite` | Continue. | Fail immediately. |
| `sufficient` | Succeed immediately, if nothing required has failed. | Ignore it and continue. |
| `optional` | Only matters if it's the only module in the stack. | |

Ubuntu's files mostly `@include` four shared files, `common-auth`, `common-account`, `common-password` and `common-session`. `/etc/pam.d/passwd` is nothing but `@include common-password`. Here's that stack:

```console verify=output
$ grep -Ev '^(#|$)' /etc/pam.d/common-password | tr -s '\t' ' '
password requisite pam_pwquality.so retry=3
password [success=1 default=ignore] pam_unix.so obscure use_authtok try_first_pass yescrypt
password requisite pam_deny.so
password required pam_permit.so
```

Read it top to bottom:

1. `pam_pwquality` asks for the new password and judges its quality, giving three attempts (`retry=3`). Because it's `requisite`, a rejected password stops everything right there.
2. `pam_unix` takes the password that was already entered (`use_authtok`), applies a few simple checks of its own (`obscure`), and writes the hash to `/etc/shadow` with `yescrypt`. That argument is why your hash starts with `$y$`. The bracket form is the general syntax behind the four keywords: `success=1` means "on success, skip the next 1 line".
3. So on success, `pam_deny` is jumped over and `pam_permit` ends the stack with success. If `pam_unix` failed, `default=ignore` falls through to `pam_deny`, which always fails.

> [!WARNING]
> A mistake in `/etc/pam.d` can lock everyone out, root included. Ubuntu generates the `common-*` files with `pam-auth-update`, which may overwrite hand edits. When you do edit PAM, keep a root shell open in another terminal until you've tested a fresh login.

## Password quality: pam_pwquality

`pam_pwquality` reads its rules from `/etc/security/pwquality.conf`, and before that from every `*.conf` file in `/etc/security/pwquality.conf.d`, in sorted order, with later settings overriding earlier ones. Arguments on the module's line in PAM override both. A drop-in file is the tidiest place for local rules. The most useful settings:

| Setting | Meaning |
|---|---|
| `minlen = N` | Minimum length (default 8; can't be set below 6). |
| `dcredit = -N` | A negative value means "at least N digits". `ucredit`, `lcredit` and `ocredit` do the same for uppercase, lowercase and other characters. |
| `minclass = N` | At least N of the four character classes. |
| `maxrepeat = N` | No more than N identical characters in a row. |
| `usercheck = 1` | Refuse passwords containing the user name (on by default). |
| `dictcheck = 1` | Refuse dictionary words, using cracklib (on by default). |
| `enforce_for_root` | Apply the rules to root too. Without it, root only sees a warning. |

Positive credit values do something subtler, letting digits or symbols count towards `minlen`. Negative values are easier to reason about.

> [!LIMITATION]
> This container doesn't include cracklib's word list (the package `cracklib-runtime`), so with the default `dictcheck = 1`, every password a user tries to set is refused with "error loading dictionary". This lesson's setup therefore adds `/etc/security/pwquality.conf.d/00-course-dictcheck.conf`, which contains `dictcheck = 0`. A normal Ubuntu Server installation has the word list and doesn't need this.

`passwd` normally reads from the keyboard, but you can feed it the current password and two copies of the new one through a pipe, which shows the checks at work. Here `carol` tries a password that's far too short:

```console verify=output exit=10
$ printf 'Carol-practice-2024\nshort\nshort\nshort\n' | sudo -u carol passwd
Current password: New password: BAD PASSWORD: The password is shorter than 8 characters
New password: BAD PASSWORD: The password is shorter than 8 characters
New password: BAD PASSWORD: The password is shorter than 8 characters
passwd: Have exhausted maximum number of retries for service
passwd: password unchanged
Changing password for carol.
```

Three attempts, because of `retry=3`, and no change. The prompts run together on one line because no one pressed Return; the "Changing password" line arrives last only because the pipe holds it back.

::exercise[quality-rules]

## What you learned

- A shadow hash reads `$id$parameters$salt$hash`. `$y$` is yescrypt, Ubuntu's default, and the salt makes equal passwords hash differently.
- `passwd` and `chpasswd` hash through PAM, so `pam_unix`'s `yescrypt` argument decides the algorithm, not `ENCRYPT_METHOD` in `login.defs`.
- `chage` sets the ageing fields: `-m`, `-M`, `-W`, `-I`, `-E`, and `-d 0` to force a change. `login.defs` only supplies defaults for new accounts.
- PAM runs `auth`, `account`, `password` and `session` stacks, and `required`, `requisite`, `sufficient` and `optional` decide how each result counts.
- `pam_pwquality` enforces rules such as `minlen` and `dcredit` from `/etc/security/pwquality.conf` and its `.d` directory.
