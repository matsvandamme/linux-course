# Changing permissions with chmod

Reading permissions is half the job; the other half is setting them. `chmod` (*change mode*) does that, and it speaks two languages: compact **octal numbers** such as `644`, and readable **symbolic modes** such as `u+x`. You'll use both, so this lesson teaches both, and then what to actually choose.

Only a file's owner (or root) may change its mode.

## Octal: three digits, one per class

Each permission bit has a value:

| Bit | Value |
|---|---|
| `r` | 4 |
| `w` | 2 |
| `x` | 1 |

Add the values for one class and you get a single digit from 0 to 7. Three digits, in the order user, group, other, describe the whole mode:

| Mode | Digits | Meaning |
|---|---|---|
| `rw-r--r--` | 4+2+0, 4+0+0, 4+0+0 = `644` | Owner reads and writes, everyone else reads. |
| `rwxr-x---` | 4+2+1, 4+0+1, 0+0+0 = `750` | Owner does everything, group reads and enters/runs, others nothing. |
| `rw-------` | 4+2+0, 0, 0 = `600` | Private to the owner. |

Every digit is unambiguous, because 4, 2 and 1 can only add up to each number in one way: 6 is always `rw-`, 5 is always `r-x`. `stat` shows the octal form with `%a`:

```console verify=output
$ stat -c '%a %A %n' /etc/passwd /etc/shadow /usr/bin/ls /home/learner
644 -rw-r--r-- /etc/passwd
640 -rw-r----- /etc/shadow
755 -rwxr-xr-x /usr/bin/ls
750 drwxr-x--- /home/learner
```

Give `chmod` a number and it sets all nine bits at once, whatever they were before:

```console verify=output
$ cd ~/lessons/chmod
$ touch demo.txt
$ chmod 640 demo.txt
$ stat -c '%a %A %n' demo.txt
640 -rw-r----- demo.txt
$ chmod 600 demo.txt
$ stat -c '%a %A %n' demo.txt
600 -rw------- demo.txt
```

::exercise[private-diary]

## Symbolic modes: change just what you mention

An octal mode replaces everything. A **symbolic mode** describes a *change*, in three parts written without spaces:

1. **who**: `u` (user, the owner), `g` (group), `o` (other), or `a` (all three);
2. **what to do**: `+` adds, `-` removes, `=` sets exactly (and clears the rest for that class);
3. **which bits**: any of `r`, `w` and `x`.

Separate several changes with commas. Watch one file change step by step:

```console verify=output
$ cd ~/lessons/chmod
$ touch sym.txt
$ chmod 600 sym.txt
$ chmod u+x sym.txt
$ stat -c '%a %A' sym.txt
700 -rwx------
$ chmod go+r sym.txt
$ stat -c '%a %A' sym.txt
744 -rwxr--r--
$ chmod u=rw,go=r sym.txt
$ stat -c '%a %A' sym.txt
644 -rw-r--r--
$ chmod a-x,o= sym.txt
$ stat -c '%a %A' sym.txt
640 -rw-r-----
```

`o=` with nothing after the `=` removes all of other's bits. Symbolic modes shine when you want to change one thing and leave the rest alone, such as "make this executable" or "stop the group writing". Octal shines when you know the exact end result.

> [!TIP]
> Always write the *who* part. `chmod +x file` without it works too, but then `chmod` skips any bits that your **umask** masks out, which can surprise you. The umask is in the last lesson of this module.

## Making a script runnable

A script needs `x` before you can run it by its path. Without it, the shell refuses:

```console verify=output exit=126
$ cd ~/lessons/chmod
$ printf '#!/bin/bash\necho "It runs!"\n' > run-me.sh
$ chmod 644 run-me.sh
$ ./run-me.sh
bash: ./run-me.sh: Permission denied
```

Exit status 126 is the shell's way of saying "found it, but couldn't run it". After `chmod u+x run-me.sh`, or `chmod 755 run-me.sh` to let everyone run it, `./run-me.sh` works.

Remember that root bypasses permission checks? Execution is the exception. The kernel lets root run a file only if **at least one** of its three `x` bits is set. Here a root shell, started with `sudo bash -c`, runs the script while only its owner has `x`, and is refused once no `x` is left:

```console verify=output exit=126
$ cd ~/lessons/chmod
$ printf '#!/bin/bash\necho "It runs!"\n' > run-me.sh
$ chmod 744 run-me.sh
$ sudo bash -c ./run-me.sh
It runs!
$ chmod 644 run-me.sh
$ sudo bash -c ./run-me.sh
bash: line 1: ./run-me.sh: Permission denied
```

That protects everyone, root included, from accidentally running a data file as a program.

::exercise[make-it-run]

## Whole trees: -R and capital X

`chmod -R` changes a directory and everything below it. It's powerful, and it has a trap: files and directories want different bits. A file almost never needs `x`, but a directory without `x` can't be entered. So:

- `chmod -R 755 dir` makes every file executable, which is untidy and risky.
- `chmod -R 644 dir` is worse: it removes `x` from the directories, so `chmod` locks itself out part-way and fails with `Permission denied`.

The answer is a capital **`X`**: it adds execute permission only to directories, and to files that already have `x` for somebody. One command gives directories `755` and plain files `644`:

```bash
chmod -R u=rwX,go=rX ~/lessons/chmod/website
```

::exercise[tidy-website]

## Choosing sensible permissions

Grant what's needed, and nothing more. These cover most everyday cases:

| Mode | Use it for |
|---|---|
| `600` | Private files: SSH keys, password files, personal notes. |
| `644` | Files anyone may read but only you change: documents, web pages, configuration. |
| `700` | Private directories, and scripts only you should run. |
| `755` | Programs and scripts for everyone; directories anyone may browse. |
| `750` / `640` | Like the above, but shared with your group only. |

> [!WARNING]
> When something doesn't work, `chmod 777` ("everyone may do everything") is tempting. Don't. It lets any user or compromised service on the machine change or replace the file. Find out which class needs which bit instead: that's what the last two lessons were for.

## What you learned

- In octal, `r`=4, `w`=2 and `x`=1, added up per class: user, group, other. `chmod 640` sets all nine bits at once.
- Symbolic modes (`u+x`, `go-w`, `u=rw,go=r`) change only what you mention.
- A script needs `x` to run by its path, and even root can't run a file with no `x` bit at all.
- `chmod -R` with capital `X` gives directories `x` without making files executable.
