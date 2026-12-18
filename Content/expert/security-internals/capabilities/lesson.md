# Capabilities

For decades Unix had two kinds of process: root, which could do anything, and everyone else, who couldn't. That is a blunt tool. A program that only needs to open a raw network socket (`ping`) shouldn't also be able to read every file, load kernel modules and change the system clock. Linux therefore splits root's powers into about forty separate **capabilities**, each one a single privilege, and lets the kernel grant them one at a time.

In this lesson you'll read a process's capability sets, decode them, give a program exactly one capability, and see why a capability the container doesn't have can't be conjured up.

## Root, split into pieces

Every privileged operation in the kernel asks "does this thread have capability X?" instead of "is this thread root?". A few examples, from `man 7 capabilities`:

| Capability | What it lets a thread do |
|---|---|
| `cap_chown` | Make arbitrary changes to file owners and groups |
| `cap_dac_override` | Bypass file read, write and execute permission checks |
| `cap_dac_read_search` | Bypass file read permission checks and directory read and execute checks |
| `cap_fowner` | Bypass checks that normally need you to *own* the file (for example `chmod` on someone else's file) |
| `cap_kill` | Send signals to processes you don't own |
| `cap_net_raw` | Use raw and packet sockets |
| `cap_setuid` | Change to any user ID |
| `cap_setfcap` | Set capabilities on a file |
| `cap_sys_admin` | A very large grab bag: mounting, namespaces, many `ioctl`s... |

`cap_sys_admin` is the one to be most wary of: it is so broad that it is nearly root again.

> [!NOTE]
> A process with UID 0 is no longer automatically all-powerful. What counts is its capabilities. In a Docker container, "root" only holds the capabilities Docker leaves it, and that is a smaller set than a real machine's root.

## The five sets of a thread

Each thread carries **five** sets of capabilities. They answer different questions:

| Set | Meaning |
|---|---|
| **Effective** | What the kernel checks when the thread does something. The set that counts right now. |
| **Permitted** | The ceiling for the effective set: what the thread *may* switch on. |
| **Inheritable** | What may be passed on across `execve`, together with the program file's own inheritable set. |
| **Bounding** | A limit on what `execve` can ever *gain*, from file capabilities, for this thread and its descendants. |
| **Ambient** | Capabilities an ordinary (unprivileged) program keeps across `execve`, without needing file capabilities. |

The kernel shows them as hexadecimal masks in `/proc/<pid>/status`. Here are yours (`$1` and `$2` of each `Cap` line):

```console verify=output
$ awk '/^Cap/ { print $1, $2 }' /proc/self/status
CapInh: 0000000000000000
CapPrm: 0000000000000000
CapEff: 0000000000000000
CapBnd: 00000000a80425fb
CapAmb: 0000000000000000
```

As an ordinary user you hold no capabilities at all: your permitted and effective sets are empty. Only the bounding set is full, and it is Docker's default. Each bit is one capability, with bit 0 for `cap_chown`, bit 1 for `cap_dac_override`, and so on. `capsh` decodes a mask for you:

```console verify=output
$ capsh --decode=00000000a80425fb
0x00000000a80425fb=cap_chown,cap_dac_override,cap_fowner,cap_fsetid,cap_kill,cap_setgid,cap_setuid,cap_setpcap,cap_net_bind_service,cap_net_raw,cap_sys_chroot,cap_mknod,cap_audit_write,cap_setfcap
```

These are the 14 capabilities that Docker keeps by default. Notice what is missing: `cap_sys_admin`, `cap_net_admin`, `cap_sys_ptrace`, `cap_sys_module`, `cap_sys_time`, and also `cap_dac_read_search`. Nothing inside this container can gain them: that's what the **bounding set** means. A root process in the container shows the same set, as both permitted and effective:

```console verify=output
$ sudo awk '/^Cap(Prm|Eff|Bnd)/ { print $1, $2 }' /proc/self/status
CapPrm: 00000000a80425fb
CapEff: 00000000a80425fb
CapBnd: 00000000a80425fb
```

(`sudo` runs `awk` as root, so `/proc/self` is the `awk` process.) Root's effective set is full, up to the bounding set. That's the rule for UID 0: when root runs a program, the kernel treats the file's capability sets as "all", and the bounding set trims them.

::exercise[decode-caps]

## What happens at execve

When a thread runs a program, the kernel computes the new sets from the old ones and from the **file's** capability sets (`F`). These are the formulas from `capabilities(7)`; `P` is the thread before, `P'` after:

```text
P'(ambient)     = (file is privileged) ? 0 : P(ambient)
P'(permitted)   = (P(inheritable) & F(inheritable)) | (F(permitted) & P(bounding)) | P'(ambient)
P'(effective)   = F(effective) ? P'(permitted) : P'(ambient)
P'(inheritable) = P(inheritable)
P'(bounding)    = P(bounding)
```

Read them in plain words:

- A program's **file permitted** capabilities are granted, but only those in the thread's *bounding* set (`F(permitted) & P(bounding)`). That's the ceiling.
- The **file effective** "bit" is a single bit, not a set. If it is on, the new permitted capabilities are switched on right away. If it is off, the program gets them only in its permitted set and must raise them itself: a *capability-aware* program does that. A *capability-dumb* program can't, so the bit is set for it.
- Inheritable and ambient capabilities carry across from the parent.

## File capabilities: setcap and getcap

A capability can be stored on the program file itself, in an extended attribute called `security.capability`. `getcap` reads it and `setcap` writes it. You already have a program with one: `ping`.

```console verify=output
$ getcap /usr/bin/ping
/usr/bin/ping cap_net_raw=ep
$ stat -c '%A %U %n' /usr/bin/ping
-rwxr-xr-x root /usr/bin/ping
```

`ping` is not a setuid program: no `s` in its mode. It carries the single capability `cap_net_raw`, with flags `ep`: the **e**ffective bit and the **p**ermitted set. When you run it, it gets raw sockets and nothing else. Compare that with the old way, setuid root, where a bug in `ping` would have meant a root shell.

Let's do the same to a small program of your own. `rawsock.c` just tries to open a raw socket:

```text
#include <stdio.h>
#include <sys/socket.h>
#include <netinet/in.h>

int main(void)
{
    if (socket(AF_INET, SOCK_RAW, IPPROTO_ICMP) < 0) {
        perror("socket");
        return 1;
    }
    puts("raw socket opened");
    return 0;
}
```

It's in `~/lessons/capabilities/demo`. Compile it and run it as yourself, then give the binary `cap_net_raw`:

```console verify=output
$ cd ~/lessons/capabilities/demo
$ gcc -o rawsock rawsock.c
$ ./rawsock; echo "exit status $?"
socket: Operation not permitted
exit status 1
$ sudo setcap cap_net_raw=ep rawsock
$ getcap rawsock
rawsock cap_net_raw=ep
$ ./rawsock
raw socket opened
$ cp rawsock rawsock-copy
$ getcap rawsock-copy
$ ./rawsock-copy; echo "exit status $?"
socket: Operation not permitted
exit status 1
```

Four things to notice:

1. `socket` failed with `Operation not permitted` (`EPERM`) because the thread lacked `cap_net_raw`. That's the typical symptom: **EPERM** when a capability is missing, and **EACCES** when ordinary file permissions say no.
2. `setcap` needs a capability itself, `cap_setfcap`, which root in this container still has. Ordinary users can't give themselves capabilities.
3. `cp` copied the bytes but not the extended attribute, so the copy lost the capability. That makes file capabilities fragile in packaging and backups. Tools keep the attribute only when you ask for extended attributes (`cp --preserve=xattr`, `rsync -X`, `tar --xattrs`) and run with enough privilege.
4. `=ep` is `setcap`'s way to say "set exactly this, with the permitted and effective flags". `cap_net_raw+ep` *adds* it to what the file already has. `setcap -r file` removes all file capabilities, and `getcap -r /usr/bin` lists every file under a directory that carries any.

> [!WARNING]
> A file capability can be as dangerous as setuid. If you give `cap_setuid` to an interpreter, a shell or `find`, anybody who can run it can become root; GTFOBins lists such programs under *Capabilities*. Never give a capability to a program that can start other programs or load arbitrary code.

::exercise[file-capability]

## The bounding set is a ceiling

Now give the same program a capability the container doesn't have. `cap_sys_admin` is not in the bounding set:

```console verify=output exit=126
$ cd ~/lessons/capabilities/demo
$ gcc -o rawsock rawsock.c
$ sudo setcap cap_sys_admin=ep rawsock
$ getcap rawsock
rawsock cap_sys_admin=ep
$ ./rawsock
bash: ./rawsock: Operation not permitted
```

`setcap` itself raised no objection: it only writes an attribute. The failure is at `execve`: the file asks for `cap_sys_admin` in its permitted *and* effective sets, the bounding set doesn't allow it, and `capabilities(7)` states the consequence for programs with the effective bit set: if the process did not obtain the full set of file permitted capabilities, `execve` fails with `EPERM`. The shell's message, `Operation not permitted`, comes from that failed `execve`, not from the program. Had the file only held `cap_sys_admin+p`, it would have started, just without the capability.

You can't fix this from inside the container. The bounding set is inherited from the parent and can only shrink, so only whoever starts the container (`docker run --cap-add`) can widen it.

::exercise[stuck-binary]

## Ambient capabilities and setpriv

File capabilities need the program file to be marked. **Ambient** capabilities work the other way round: a parent hands capabilities to an unprivileged child and its descendants, without touching any file. `setpriv` can set them up. This command starts as root, becomes `learner`, keeps only `cap_kill` (plus `cap_chown` in the bounding set), and runs `awk` to show the result:

```console verify=output
$ sudo setpriv --reuid=learner --regid=learner --clear-groups --inh-caps=+kill --ambient-caps=+kill --bounding-set=-all,+kill,+chown awk '/^Cap/ { print $1, $2 }' /proc/self/status
CapInh: 0000000000000020
CapPrm: 0000000000000020
CapEff: 0000000000000020
CapBnd: 0000000000000021
CapAmb: 0000000000000020
```

`0x20` is bit 5, `cap_kill`. `awk` is an ordinary program with no file capability, yet it holds `cap_kill` in its effective set: the ambient set carried it through `execve`. The bounding set also has bit 0, `cap_chown`, which the process may be given by a file capability but doesn't hold. `getpcaps <pid>` and `capsh --print` show the same information in words.

## How sudo, setuid and capabilities relate

All three answer the question "how does an ordinary user run something with more power?":

| Mechanism | Who decides | What the program gets |
|---|---|---|
| `sudo` | The administrator's rules in `sudoers` | Runs as another user, normally root, with all of root's capabilities (up to the bounding set) |
| setuid bit | The owner and mode of the program file | Runs as the file's owner. For root-owned files that's every capability |
| File capabilities | The `security.capability` attribute of the file | Only the listed capabilities, still running as you |
| Ambient capabilities | The parent process | Only the listed capabilities, for descendants too |

Capabilities don't replace the others, they let you give a program *less*. When you can choose, a file capability on a small, reviewed program beats a setuid-root one, and a narrow `sudo` rule beats both for a task that needs a human. The next lessons look at how little a process can be allowed to do, and at how people accidentally hand out more.

## What you learned

- Capabilities split root into separate privileges. A thread has permitted, effective, inheritable, bounding and ambient sets, and `/proc/<pid>/status` shows them as hex masks that `capsh --decode` turns into names.
- At `execve` a file's capabilities are limited by the bounding set. A file capability with the effective bit that the bounding set forbids makes the `execve` fail with `EPERM`.
- `setcap cap_x=ep file` grants one capability to a program file (this needs `cap_setfcap`), `getcap` reads it and `setcap -r` removes it. `ping` uses `cap_net_raw` instead of setuid, and plain `cp` loses the attribute.
- Ambient capabilities (`setpriv --ambient-caps`) let an unprivileged process pass capabilities down without file capabilities.
