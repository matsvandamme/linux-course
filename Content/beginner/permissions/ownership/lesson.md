# Users, groups and ownership

Linux is a multi-user system: many people, and many background services, share one machine. To keep them out of each other's files, the kernel tags every process with *who* is running it and every file with *who* owns it. This module is about the rules that connect the two. It starts with the "who".

## Who am I? id and groups

Every account has a **user ID** (UID), a number. Every account also belongs to one or more **groups**, each with its own **group ID** (GID). `id` shows all of them for the current user:

```console verify=output
$ id
uid=1000(learner) gid=1000(learner) groups=1000(learner)
```

Read it from left to right:

- `uid=1000(learner)`: your user ID is 1000, and its name is `learner`.
- `gid=1000(learner)`: your **primary group**. New files you create get this group. Ubuntu creates a private group with the same name for each new user.
- `groups=1000(learner)`: every group you're a member of. Here it's only your own group; on a shared machine you'd often see more, such as `sudo` or `adm`.

`groups` prints just the group names, and both commands accept another user's name:

```console verify=output
$ groups
learner
$ id root
uid=0(root) gid=0(root) groups=0(root)
```

The names are only labels. Inside the kernel, a process carries numbers, and `id` looks the names up in `/etc/passwd` and `/etc/group`, two text files you'll explore in the Users and groups module.

::exercise[meet-the-visitor]

## Who owns this file? ls -l

Every file stores two IDs: an **owner** (a user) and a **group**. `ls -l` shows them in its third and fourth columns. Here's a file whose date is fixed with `touch -d` (set this date instead of now), so that the output is the same for you:

```console verify=output
$ cd ~/lessons/ownership
$ touch -d '2025-01-01 09:30' notes.txt
$ ls -l notes.txt
-rw-r--r-- 1 learner learner 0 Jan  1  2025 notes.txt
```

| Column | Here | Meaning |
|---|---|---|
| 1 | `-rw-r--r--` | The file type and permission bits: the next lesson. |
| 2 | `1` | The number of hard links. |
| 3 | `learner` | The **owner**. |
| 4 | `learner` | The **group**. |
| 5 | `0` | The size in bytes. |
| 6–8 | `Jan  1  2025` | The modification time. Files older than six months show the year instead of the time. |
| 9 | `notes.txt` | The name. |

You created the file, so you're its owner, and it got your primary group. The owner and the group are independent: a file can belong to one user and a completely different group.

`ls -n` shows the raw numbers instead of the names, which proves that the file really stores IDs:

```console verify=output
$ ls -ln ~/lessons/ownership/notes.txt
-rw-r--r-- 1 1000 1000 0 Jan  1  2025 /home/learner/lessons/ownership/notes.txt
```

When you only want the ownership, `stat` with a format is tidier, and it doesn't depend on dates. `%U` and `%G` are the owner and group names, `%u` and `%g` the numbers:

```console verify=output
$ stat -c '%U %G %u %g %n' /etc/passwd /etc/shadow
root root 0 0 /etc/passwd
root shadow 0 42 /etc/shadow
```

> [!TIP]
> If `ls -l` shows a number where a name should be, the file belongs to an ID that has no account any more, for example after a user was deleted. The number is the truth; the name was always just a lookup.

::exercise[whose-file]

## Why root is special

The user with UID 0 is called **root**, the administrator. For ordinary users the kernel checks permissions on every file access, but a process running as root skips nearly all of those checks. (The manual calls them *discretionary access control*, DAC: the owner of a file decides who may use it.)

You can see the difference with `/etc/shadow`, which holds the password hashes. Its group, `shadow`, may read it, and everyone else may not:

```console verify=output exit=1
$ cat /etc/shadow
cat: /etc/shadow: Permission denied
```

Run the same command as root with `sudo`, which you'll meet properly later in this module, and it works. Here the output goes to `/dev/null`, a bin that discards everything, so the hashes aren't printed:

```console verify=output
$ sudo cat /etc/shadow > /dev/null && echo "root read it"
root read it
```

That power is exactly why you don't work as root all the time: one typo in a root shell can damage the whole system, and nothing stops it. You stay `learner` (`$` in your prompt) and borrow root's power for single commands. A root shell shows `#` instead of `$`.

> [!NOTE]
> Root's power is a set of kernel *capabilities*, such as `CAP_DAC_OVERRIDE` (ignore read and write permissions) and `CAP_CHOWN` (change any file's owner). There is one surprising exception, which you'll see in the chmod lesson: even root can't *run* a file that has no execute permission at all.

## What you learned

- `id` and `groups` show your UID, your primary group and every group you belong to.
- Every file has an owner and a group, shown in columns 3 and 4 of `ls -l`. `ls -n` and `stat -c '%u %g'` show the numbers behind the names.
- The kernel stores numbers; names are looked up in `/etc/passwd` and `/etc/group`.
- Root (UID 0) bypasses ordinary permission checks, which is why you use it only when you need it.
