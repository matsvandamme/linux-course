# Linux security modules

Permissions (user, group, others) and capabilities answer "who is this process, and what is it allowed to do in general?". Neither can say "the web server may read `/var/www` and nothing else on the disk, even though it runs as a user who could". That job belongs to the **Linux Security Modules** (LSMs): a kernel framework that lets a policy, written by the administrator or by the program itself, restrict processes further.

This lesson covers how the framework works, what this kernel has, how AppArmor and SELinux differ, how Docker uses them, and finally Landlock, a security module you can use as an ordinary user.

## DAC and MAC

The permission bits you know are **discretionary access control** (DAC): the owner of a file decides who may use it, and root may override. **Mandatory access control** (MAC) adds a policy that users, file owners and even root can't change from inside the confined process. The SELinux Notebook gives the order precisely: the DAC checks are carried out first, and if they pass, the security module is consulted. A MAC policy can therefore only *remove* access, never grant what DAC denies.

## Hooks, modules and stacking

The kernel code that handles a file open, a socket creation or an `execve` contains **hooks**: calls into the LSM framework at the points where a security decision matters. Each active module registers functions for the hooks it cares about, and the operation proceeds only if every module agrees.

The name "module" is misleading, because LSMs are not loadable kernel modules. They are chosen when the kernel is built (`CONFIG_LSM`, a list in order), and the boot command line can override that with `lsm=`. The kernel documentation describes two kinds:

- The **capabilities** module is always active (it is what the last lesson was about).
- **Major** modules are complete MAC policies: SELinux, AppArmor, Smack, TOMOYO. The documentation says there is normally at most one.
- **Minor** modules add a specific behaviour and can be *stacked* with the rest, in the order of `CONFIG_LSM`: for example Yama (ptrace limits), LoadPin and SafeSetID, Lockdown and **Landlock**. There is also a `bpf` module that lets eBPF programs attach to LSM hooks.

On a machine that lets you see it, the list of active modules in order is in `/sys/kernel/security/lsm`.

## What this kernel has

Every process also has per-module attributes, which the kernel shows under `/proc/<pid>/attr/`. Let's see what this system offers for the usual tools:

```console verify=output
$ aa-status; echo "exit status $?"
apparmor not present.
exit status 1
$ cat /sys/kernel/security/lsm; echo "exit status $?"
cat: /sys/kernel/security/lsm: No such file or directory
exit status 1
$ cat /proc/self/attr/current; echo "exit status $?"
cat: /proc/self/attr/current: Invalid argument
exit status 1
```

None of the three works here, for different reasons:

- `aa-status` says AppArmor isn't there. `/sys/module/apparmor` doesn't exist either.
- `/sys/kernel/security/lsm` doesn't exist because **securityfs**, the pseudo file system that provides it, isn't mounted inside the container (and a container can't mount it without `CAP_SYS_ADMIN`).
- `/proc/self/attr/current` would hold a process's AppArmor profile or SELinux context. The kernel answers `EINVAL` when no loaded module implements that attribute.

So how do you find out what the kernel has? The kernel publishes its build configuration in `/proc/config.gz`:

```bash
zcat /proc/config.gz | grep -E '^CONFIG_LSM=|SECURITY_(APPARMOR|SELINUX|LANDLOCK|YAMA)|BPF_LSM'
```

Run it. On the VM behind Docker Desktop this prints `CONFIG_LSM="yama,loadpin,safesetid,integrity,bpf,landlock"`, then `CONFIG_BPF_LSM=y` and `CONFIG_SECURITY_LANDLOCK=y`, and `# CONFIG_SECURITY_APPARMOR is not set`, `# CONFIG_SECURITY_SELINUX is not set` and `# CONFIG_SECURITY_YAMA is not set` (the exact lines depend on your Docker Desktop version). Read it carefully: `CONFIG_LSM` is only the *order and the candidates*. A name in that list whose `CONFIG_SECURITY_…` switch is off simply isn't started. What this kernel really starts is the capabilities module, `bpf` and **Landlock** (`integrity` in the list is the file-integrity infrastructure, not an access-control policy).

::exercise[built-in-lsms]

> [!LIMITATION]
> No AppArmor and no SELinux means nothing in this course can load a profile into the kernel, confine a process or produce a denial. What you can do here is read profiles and contexts, check profile syntax with `apparmor_parser -Q -K` (see the *Updates and mandatory access control* lesson), and use Landlock, which this kernel does support.

## AppArmor: confinement by path

AppArmor (Ubuntu, Debian and SUSE) attaches a **profile** to a program. The kernel documentation puts it simply: tasks that have no profile defined run unconfined, so only normal DAC applies. A profile names what the program may touch, mostly **by path**, together with the capabilities it may use. You met the syntax and the enforce and complain modes in the security module; this lesson adds the points that matter for understanding how it relates to the rest:

- It's path-based: a rule names a path, so what counts is the path the program uses to reach a file. That is simple to read and write; the trade-off is that policy follows names, not the file itself.
- A profile follows the program through `execve`. Execute rules in the profile say what happens to the child: `Px` runs it under a profile of its own, `Cx` under a sub-profile and `ix` makes it inherit the parent's profile (see `man apparmor.d`).
- `/proc/self/attr/current` shows the profile of the process, or `unconfined`.

## SELinux: confinement by label

SELinux (Fedora, Red Hat Enterprise Linux and relatives, Android) works on **labels** instead of paths. *Every* process and object (file, socket, port) carries a security context stored with the object, and policy rules talk about contexts. A context is `user:role:type:level`:

| Field | Meaning |
|---|---|
| user | The **SELinux user**, not your Linux login: Linux accounts are mapped to SELinux users by configuration. |
| role | Which types the user may enter. Files get the special role `object_r`. |
| type | The heart of the policy. For a process it's its **domain** (`httpd_t`); for an object, its type (`httpd_sys_content_t`). By convention types end in `_t`. |
| level | Optional MLS/MCS range: a **sensitivity** such as `s0` and zero or more **categories** such as `c0.c1023`, or a range of two levels joined with `-`. |

This is **type enforcement**: policy is a long list of statements of the form "processes in domain `httpd_t` may read objects of type `httpd_sys_content_t`", and anything not explicitly allowed is denied. The *targeted* policy that Fedora and RHEL ship confines only some services and leaves ordinary user processes in the `unconfined_t` domain, so confinement starts where the policy defines a domain. The multi-level part (MLS), based on the Bell-LaPadula model, adds the "no read up, no write down" rules for classified data, and MCS uses categories to separate, for example, containers from each other.

On a real SELinux system, `ls -Z` and `ps -Z` show the contexts. Here is what the same commands print on this kernel, where nothing labels anything:

```console verify=output
$ ls -Z /etc/hostname
? /etc/hostname
$ ps -o label= -p $$
-
$ id -Z; echo "exit status $?"
id: --context (-Z) works only on an SELinux-enabled kernel
exit status 1
```

The question mark and the dash are the tools' way of saying "no context". `contexts.txt` in your lesson folder has a real-looking `ps -eZ` and `ls -Z` pair, and that is the format you will meet on Red Hat systems.

::exercise[read-a-context]

Two practical consequences. A file keeps its label when it's *moved*, so a file moved into a web root from a home directory arrives with a home-directory type and the web server is denied; on Red Hat systems, `restorecon` puts the right label back. And when SELinux denies something, the fix is to correct the label or switch a policy boolean, not to turn SELinux off.

## Docker and LSMs

A container is a set of processes, so an LSM can confine it like any other process. Docker generates a profile named `docker-default` from a template in the moby repository and loads it into the kernel at start-up **if the host runs AppArmor**; `--security-opt apparmor=<profile>` chooses another profile, and a profile named `unconfined` turns the confinement off. Privileged containers use `unconfined` unless you name a profile. On SELinux hosts Docker can instead apply the context given with `--security-opt label=…`. You have seen how seccomp, capabilities and an LSM stack: the container's process has a reduced capability set, a syscall filter, and, where the host supports it, a MAC profile. Each layer restricts something different, so a gap in one doesn't open the others.

Docker Desktop's VM doesn't have AppArmor or SELinux, which is why this container's `/proc/self/attr/current` is unreadable. The `docker-default` profile never loads here; only capabilities and seccomp confine your session.

## Landlock: a sandbox you can build yourself

Landlock is an LSM designed to be used by **unprivileged programs to restrict themselves**. There is no policy file and no administrator: a process describes what it may still do, the kernel enforces it for the process and all its descendants, and there's no way back. Three system calls do the work:

1. `landlock_create_ruleset` creates a *ruleset* and declares which access rights it **handles**. A handled right is denied unless a rule allows it; rights the ruleset doesn't handle stay unrestricted.
2. `landlock_add_rule` adds rules. A path-beneath rule says "these rights are allowed beneath this directory (given as an open file descriptor)".
3. `landlock_restrict_self` enforces the ruleset on the calling thread. Before that, an unprivileged process must set `no_new_privs` (the flag from the seccomp lesson), or the kernel refuses.

Rulesets stack: each new one can only narrow what the earlier ones allow. The file-system rights include `READ_FILE`, `READ_DIR`, `EXECUTE`, `WRITE_FILE`, `REMOVE_FILE`, `REMOVE_DIR`, the `MAKE_*` family (`MAKE_REG`, `MAKE_DIR`, `MAKE_SYM` and more), and the newer `REFER` (ABI 2), `TRUNCATE` (ABI 3) and `IOCTL_DEV` (ABI 5). **ABI versions** grow as the kernel does (ABI 4 added TCP bind and connect rules), and a careful program asks which version it has with `landlock_create_ruleset(NULL, 0, LANDLOCK_CREATE_RULESET_VERSION)` and uses only what's supported. Ask this kernel:

```text
#include <stdio.h>
#include <unistd.h>
#include <sys/syscall.h>
#include <linux/landlock.h>

int main(void)
{
    long abi = syscall(SYS_landlock_create_ruleset, NULL, 0, LANDLOCK_CREATE_RULESET_VERSION);
    printf("Landlock ABI version: %ld\n", abi);
    return 0;
}
```

Save it as `abi.c`, compile it with `gcc -o abi abi.c` and run `./abi`. On the Docker Desktop kernel used while writing this lesson it printed `Landlock ABI version: 8`; a negative number would mean the kernel has no Landlock (`errno` says `ENOSYS` or `EOPNOTSUPP`). Docker's seccomp profile allows the three Landlock system calls, so a program inside a container can sandbox itself.

Now do it yourself. `main.c` is the test harness, `restrict.c` is where you work: it creates the ruleset and the rule, sets `no_new_privs` and enforces it, once you decide which rights to handle and which to give back below the directory.

::exercise[landlock-sandbox]

Landlock and the other LSMs complement each other. seccomp could never tell `openat("/etc/passwd")` from `openat("/tmp/x")`, since the path is behind a pointer; Landlock can, because it hooks the file system, not the system call. That makes it the natural next layer for a program that wants to shed rights after start-up.

## What you learned

- LSMs are hooks in the kernel, built in at compile time (`CONFIG_LSM`, `lsm=`), stacked in order, and consulted after the ordinary DAC checks, so they can only restrict. `/sys/kernel/security/lsm` lists the active ones where securityfs is mounted; `/proc/config.gz` shows what was compiled in.
- AppArmor confines programs by path with profiles; SELinux labels every process and object with `user:role:type:level` and enforces policy on types. Neither is present in this VM: `aa-status` says `apparmor not present.`, and `ls -Z` and `ps -Z` print `?` and `-`.
- Docker's `docker-default` AppArmor profile is loaded only on hosts with AppArmor; `--security-opt apparmor=` and `unconfined` change it. Each layer (capabilities, seccomp, MAC) restricts something different.
- Landlock lets an unprivileged process sandbox itself: create a ruleset of handled rights, add path-beneath rules, set `no_new_privs`, restrict. Handled rights are denied unless allowed; the ABI version tells you what the kernel supports.
