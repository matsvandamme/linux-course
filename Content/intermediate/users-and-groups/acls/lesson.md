# Access control lists

Classic permissions know exactly three parties: the owner, one group, and everyone else. Real life doesn't always fit. *bob from accounting should read this one report*, and you don't want to make a group just for him, or open the file to everybody. **Access control lists** (ACLs) let you add permissions for individual users and extra groups, on top of the classic bits.

This lesson's playground is `/srv/acls`, a directory that belongs to you. It's outside your home directory on purpose: `/home/learner` has mode `750`, so other users can't enter it, whatever the ACLs on the files inside say.

## Reading an ACL: getfacl

Every file already has an ACL: the classic permissions, written out as three entries. Create a private file and look:

```console verify=output exit=1
$ cd /srv/acls
$ echo 'Meeting at ten.' > notes.txt
$ chmod 640 notes.txt
$ getfacl notes.txt
# file: notes.txt
# owner: learner
# group: learner
user::rw-
group::r--
other::---

$ sudo -u bob cat notes.txt
cat: notes.txt: Permission denied
```

`user::`, `group::` and `other::`, with nothing between the colons, are the owner, the owning group and everyone else: the same `rw-r-----` that `ls -l` shows. bob is none of the first two, so he falls under `other`, which has no rights.

## Adding entries: setfacl -m

`setfacl -m` (*modify*) adds or changes entries. `u:NAME:PERMS` is a named user, `g:NAME:PERMS` a named group. Only the file's owner, or root, may change its ACL:

```console verify=output
$ cd /srv/acls
$ setfacl -m u:bob:r notes.txt
$ ls -l notes.txt | cut -c1-11
-rw-r-----+
$ getfacl -c notes.txt
user::rw-
user:bob:r--
group::r--
mask::r--
other::---

$ sudo -u bob cat notes.txt
Meeting at ten.
```

Three things changed:

- There's a new entry, `user:bob:r--`, and bob can read the file.
- `ls -l` shows a `+` after the mode. That's your only hint that a file has more permissions than the nine letters show, so learn to spot it.
- A `mask::` entry appeared. That's the next section's topic.

`-c` leaves out the three comment lines at the top. Other entry forms you'll use:

| Command | Effect |
|---|---|
| `setfacl -m g:devs:rw FILE` | Give the group `devs` read and write access. |
| `setfacl -x u:bob FILE` | Remove bob's entry. |
| `setfacl -b FILE` | Remove all extra entries, leaving the classic permissions. |
| `setfacl -R -m u:bob:rX DIR` | Apply recursively. Capital `X` means execute only for directories, and for files that are already executable by someone. |

::exercise[grant-bob-read]

## The mask: an upper limit

The **mask** is the maximum that any named user, any named group and the owning group can get. Each of those entries is combined with the mask, and only rights present in both count. The owner and `other` aren't affected.

The twist is where the mask lives. Once a file has an ACL, the middle three letters of `ls -l`, the "group" bits, **show and set the mask**, not the owning group's entry. So a harmless-looking `chmod` can silently take bob's access away:

```console verify=output exit=1
$ cd /srv/acls
$ chmod g-r notes.txt
$ getfacl -c notes.txt | tr '\t' ' '
user::rw-
user:bob:r-- #effective:---
group::r-- #effective:---
mask::---
other::---

$ sudo -u bob cat notes.txt
cat: notes.txt: Permission denied
```

bob's entry still says `r--`, but `#effective:---` tells the truth: the mask is `---`, so he gets nothing. (`getfacl` separates that comment with a tab, which `tr` turns into a space here.) Raise the mask again, with `chmod g+r` or `setfacl -m m::r`, and his entry works again.

> [!TIP]
> When an ACL "doesn't work", run `getfacl` and look for `#effective`. If it's there, the mask is the culprit. Also note that `setfacl -m` recalculates the mask to cover all entries, unless you pass `-n`.

::exercise[fix-mask]

## Default ACLs: inherited by new files

An ACL on a directory controls access to the directory itself. To make **new** files inside it get entries automatically, give the directory a **default ACL** with `setfacl -d`. Default entries are only templates: they do nothing for the directory itself, but each new file or subdirectory created inside copies them as its access ACL, and new subdirectories copy them as their own default ACL too.

```console verify=output
$ cd /srv/acls
$ mkdir shared
$ setfacl -d -m u:bob:rwX shared
$ getfacl -c shared
user::rwx
group::r-x
other::r-x
default:user::rwx
default:user:bob:rwx
default:group::r-x
default:mask::rwx
default:other::r-x

$ touch shared/plan.txt
$ stat -c '%A %n' shared/plan.txt
-rw-rw-r-- shared/plan.txt
$ getfacl -c shared/plan.txt | tr '\t' ' '
user::rw-
user:bob:rwx #effective:rw-
group::r-x #effective:r--
mask::rw-
other::r--
```

`plan.txt` was created with a `user:bob` entry it inherited. Two details are worth noticing:

- The program creating a file still decides the maximum. `touch` asks for `rw-rw-rw-`, without execute, so the mask became `rw-` and bob's inherited `rwx` is effectively `rw-`. Execute bits aren't handed out by accident.
- With a default ACL, your **umask is ignored** for that directory; the default entries decide instead. That's why the group bits show `rw-` here although your umask normally removes group write.

Existing files aren't touched by a default ACL. To fix those too, use `setfacl -R -m` as well.

::exercise[default-acl]

## Things that lose ACLs

- **Copying**: plain `cp` creates a new file and doesn't copy ACLs. `cp -p` or `cp -a` preserve them, and so does `mv` within one filesystem.
- **Archiving**: `tar` needs `--acls` when creating and extracting, and `rsync` needs `-A`.
- **Filesystems**: ext4, XFS and Btrfs support ACLs and enable them by default; some others, such as FAT, don't support them at all.

To back up and restore all ACLs of a tree, `getfacl -R DIR > acls.txt` writes them in a text form, and `setfacl --restore=acls.txt` puts them back.

## What you learned

- `getfacl` shows a file's ACL, and a `+` after the mode in `ls -l` says there's more than the classic permissions.
- `setfacl -m u:NAME:PERMS` and `g:NAME:PERMS` add entries; `-x` removes one and `-b` removes them all.
- The **mask** caps named users, named groups and the owning group. Once an ACL exists, `chmod` on the group bits changes the mask, and `#effective` shows the result.
- A **default ACL** (`setfacl -d`) on a directory is inherited by new files and subdirectories created inside it.
