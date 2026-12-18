# Reading permission bits

You know that every file has an owner and a group. Now for the other half of the story: the nine **permission bits** that say what the owner, the group and everybody else may do with it. Reading them fluently is a skill you'll use every day, and the rules hold a couple of surprises.

## Ten characters

The first column of `ls -l`, or `%A` in `stat`, is ten characters long:

```console verify=output
$ stat -c '%A %U %G %n' /etc/passwd /etc/shadow /usr/bin/ls /home/learner
-rw-r--r-- root root /etc/passwd
-rw-r----- root shadow /etc/shadow
-rwxr-xr-x root root /usr/bin/ls
drwxr-x--- learner learner /home/learner
```

The first character is the **file type**: `-` for a regular file, `d` for a directory, `l` for a symbolic link. The other nine are three groups of three, one per **class** of user:

```text
 -   rwx   r-x   r-x
type user  group other
```

- **user** (`u`): the file's owner;
- **group** (`g`): members of the file's group;
- **other** (`o`): everyone else.

Each group of three is always in the order `r`, `w`, `x`, and a dash means "not granted". So `/etc/shadow` is `rw-` for its owner root, `r--` for the group `shadow` and `---` for everyone else.

## What r, w and x mean for a file

| Bit | Name | On a regular file |
|---|---|---|
| `r` | read | Read the contents: `cat`, `less`, copying it. |
| `w` | write | Change the contents: edit it, append to it, truncate it. |
| `x` | execute | Run it as a program or script. |

Notice what's missing: deleting or renaming a file isn't in the list. Those change the *directory* the file is in, so they depend on the directory's permissions, as you'll see below.

## Which class are you? The first match wins

When a process opens a file, the kernel picks **exactly one** class for it and uses only those three bits:

1. If you're the file's owner, the **user** bits apply.
2. Otherwise, if you're a member of the file's group, the **group** bits apply.
3. Otherwise, the **other** bits apply.

The kernel stops at the first class that matches. It never "falls through" to a more generous class. That means an owner can be locked out of a file that everybody else can read. (`chmod`, which sets these bits, is the next lesson.)

```console verify=output exit=1
$ cd ~/lessons/permission-bits
$ rm -f locked.txt
$ echo "top secret" > locked.txt
$ chmod 044 locked.txt
$ stat -c '%A %U %G %n' locked.txt
----r--r-- learner learner locked.txt
$ cat locked.txt
cat: locked.txt: Permission denied
```

(`rm -f` removes the file from any earlier try, without complaining if there's none.) You own `locked.txt`, so the kernel uses the user bits, `---`, and refuses. The `r` for group and other is never consulted for you.

> [!WARNING]
> A common mistake is to read the permissions as "the most generous class that fits me". It's not: it's the *first* class that fits. When a file mysteriously refuses you, find out which class you're in first.

::exercise[who-can-read]

## What r, w and x mean for a directory

A directory is a list of names, each pointing to a file. The same three bits mean something different here:

| Bit | On a directory |
|---|---|
| `r` | **List** the names inside it (`ls`). |
| `w` | **Change the list**: create, delete and rename entries. It only works together with `x`. |
| `x` | **Enter and pass through** it: `cd` into it, and reach the files inside by name. Also called *search* permission. |

`r` and `x` are separate, and you can have one without the other.

### r without x: you can list but not enter

```console verify=output exit=1
$ cd ~/lessons/permission-bits
$ mkdir -p box && chmod 755 box
$ echo hi > box/inside.txt
$ chmod 644 box
$ ls box
inside.txt
$ cat box/inside.txt
cat: box/inside.txt: Permission denied
```

With `rw-` you can read the list of names, but without `x` you can't reach any file through the directory, not even a file whose own permissions would allow it.

::exercise[list-only]

### x without r: you can enter but not list

```console verify=output exit=2
$ cd ~/lessons/permission-bits
$ mkdir -p box2 && chmod 755 box2
$ echo hi > box2/inside.txt
$ chmod 100 box2
$ cat box2/inside.txt
hi
$ ls box2
ls: cannot open directory 'box2': Permission denied
```

With only `x` (`--x`) you can open files inside if you already know their names, but you can't see the list. Every directory in a path needs `x`: to read `/home/learner/notes.txt`, you need `x` on `/`, `/home` and `/home/learner`, and `r` on the file itself.

::exercise[enter-only]

### Deleting is about the directory

Deleting a file removes its name from the directory, so it needs `w` and `x` on the directory. The file's own bits don't matter:

```console verify=output exit=1
$ cd ~/lessons/permission-bits
$ mkdir -p box3 && chmod 755 box3
$ touch box3/readonly.txt box3/keep.txt
$ chmod 444 box3/readonly.txt
$ rm -f box3/readonly.txt
$ ls box3
keep.txt
$ chmod 555 box3
$ rm -f box3/keep.txt
rm: cannot remove 'box3/keep.txt': Permission denied
```

The read-only file disappeared, because the directory was writable. Once the directory became `r-x`, even a file you own and could write to was safe from deletion.

> [!NOTE]
> Two things can override what you read here. Root skips these checks, as you saw in the previous lesson. And a `+` after the ten characters in `ls -l`, such as `-rw-r--r--+`, means the file also has an **access control list** (ACL) with extra rules for named users or groups. ACLs are covered in the Users and groups module.

## What you learned

- The mode string is a type character, then `rwx` for user, group and other.
- The kernel picks one class, owner first, then group, then other, and uses only that class's bits.
- On a directory, `r` lists, `x` lets you enter and reach files by name, and `w` (with `x`) lets you create, delete and rename entries.
- Whether you can delete a file depends on the directory, not on the file.
