# seccomp

Every request a program makes to the kernel (open a file, start a process, change the clock) is a **system call**. Linux has more than 300 of them, and most programs use only a few dozen. **seccomp** (secure computing mode) lets a process give up the rest: it installs a small filter that the kernel runs before every system call, and the filter can allow the call, refuse it, or kill the process.

This is how container runtimes shrink the attack surface of the kernel. In this lesson you'll read the seccomp state of processes, see what Docker's default profile refuses in this very container, and write a filter of your own.

## Two modes

A process is in one of three seccomp states, shown by the `Seccomp:` line in `/proc/<pid>/status`:

| `Seccomp:` | Mode | Meaning |
|---|---|---|
| `0` | disabled | no filtering |
| `1` | strict | only `read`, `write`, `_exit` and `sigreturn` are allowed; anything else kills the process with `SIGKILL` |
| `2` | filter | a BPF program decides, for each system call, what happens |

**Strict mode** is the original and is too limiting for real programs. **Filter mode** (on x86 since Linux 3.5, on 64-bit Arm since 3.19) is what everyone uses: you hand the kernel a program in **classic BPF**, the same tiny instruction set used for packet filters. A filter can't be removed, is inherited by every child process and survives `execve`. You can add more filters later, never fewer: when several exist they all run (the newest first) and the strictest verdict wins.

Two more lines of `/proc/<pid>/status` belong here: `Seccomp_filters:` counts the filters attached to the process, and `NoNewPrivs:` shows a flag we meet shortly. Look at your own shell:

```console verify=output
$ awk '/^(NoNewPrivs|Seccomp|Seccomp_filters):/ { print $1, $2 }' /proc/self/status
NoNewPrivs: 0
Seccomp: 2
Seccomp_filters: 1
```

Your shell is in filter mode with one filter. You never installed it: the container runtime (Docker) did, before it started the first process of the container, and every process here inherits it.

::exercise[filter-count]

## The verdicts

For each system call the filter returns an **action**. In order of precedence, from the kernel documentation (the most severe wins when there are several filters):

| Action | What happens |
|---|---|
| `SECCOMP_RET_KILL_PROCESS` | the whole process is killed, the call isn't run |
| `SECCOMP_RET_KILL_THREAD` | only the calling thread is killed |
| `SECCOMP_RET_TRAP` | the process gets `SIGSYS` instead of running the call |
| `SECCOMP_RET_ERRNO` | the call isn't run and fails with the errno in the low 16 bits of the verdict |
| `SECCOMP_RET_USER_NOTIF` | the call is handed to a supervising process in user space, which decides |
| `SECCOMP_RET_TRACE` | a ptrace tracer is notified |
| `SECCOMP_RET_LOG` | the call runs and is logged |
| `SECCOMP_RET_ALLOW` | the call runs |

Your kernel reports which of these it supports:

```console verify=output
$ cat /proc/sys/kernel/seccomp/actions_avail
kill_process kill_thread trap errno user_notif trace log allow
```

`ERRNO` is the friendly one: the program sees an ordinary failed call and can handle it, while `KILL` is for "this should never happen". `LOG` is useful while you build a profile: run with `LOG` for everything, collect what the program really uses, then tighten.

## What Docker's default profile refuses

Docker applies a **default seccomp profile** to every container unless told otherwise (`--security-opt seccomp=unconfined` turns it off, `--security-opt seccomp=profile.json` replaces it). It's a JSON file in the moby repository, `profiles/seccomp/default.json`, and its approach is an **allowlist**: the default action is to fail the call, and the file lists the calls that are allowed.

```text
{
	"defaultAction": "SCMP_ACT_ERRNO",
	"defaultErrnoRet": 1,
	"archMap": [ { "architecture": "SCMP_ARCH_X86_64", ... }, { "architecture": "SCMP_ARCH_AARCH64", ... }, ... ],
	"syscalls": [
		{ "names": [ "accept", "accept4", ..., "getppid", ... ], "action": "SCMP_ACT_ALLOW" },
		{ "names": [ "personality" ], "action": "SCMP_ACT_ALLOW",
		  "args": [ { "index": 0, "value": 0, "op": "SCMP_CMP_EQ" } ] },
		...
		{ "names": [ "bpf", "clone", "mount", "unshare", ... ], "action": "SCMP_ACT_ALLOW",
		  "includes": { "caps": [ "CAP_SYS_ADMIN" ] } },
		{ "names": [ "clone3" ], "action": "SCMP_ACT_ERRNO", "errnoRet": 38,
		  "excludes": { "caps": [ "CAP_SYS_ADMIN" ] } }
	]
}
```

(An abridged excerpt.) Reading it:

- `defaultErrnoRet: 1` is errno 1, `EPERM`. A call that isn't on the list fails with "Operation not permitted". The profile is written for several architectures at once, because syscall numbers differ between them; the runtime translates the names into the right numbers.
- Some calls are allowed **only with particular arguments**. `personality` is allowed only for a few values; the one that disables address-space randomisation (`ADDR_NO_RANDOMIZE`) isn't among them. That's why `gdb` warns that it can't disable ASLR in a container.
- Calls under `includes.caps` are added to the filter only when the container holds that capability. A container without `CAP_SYS_ADMIN` can't `mount`, `unshare`, or `clone` into new namespaces, and `clone3` is answered with errno 38, `ENOSYS`, so that libraries fall back to the older `clone`.
- Docker's documentation says the profile blocks around 44 of the 300+ system calls, among them `add_key`, `keyctl` and `request_key` (the kernel keyring isn't namespaced) and `personality`.

Docker's seccomp page calls the result moderate protection with wide application compatibility. Now see it from inside. `blocked.c` tries five calls:

```console verify=output
$ cd ~/lessons/seccomp/demo
$ gcc -o blocked blocked.c
$ ./blocked
getppid      works
keyctl       fails: Operation not permitted
personality  fails: Operation not permitted
unshare      fails: Operation not permitted
mount        fails: Operation not permitted
```

Be careful with what this proves. `unshare` and `mount` would fail for you on any Linux, because you lack `CAP_SYS_ADMIN`. But `keyctl` (asking for your session keyring) and `personality` (setting `ADDR_NO_RANDOMIZE`) normally work for an ordinary user. Here they fail with `EPERM` because the filter says so: the call never reaches the kernel's own permission checks. You can't tell the two causes apart from the errno alone. The `Seccomp: 2` line is your evidence.

> [!LIMITATION]
> You can't try strict mode here. A process that already has a filter can't switch to a different mode, and every process in this container has Docker's filter. The call fails with `EINVAL`, the error `seccomp(2)` documents for "a mode has already been set, and the operation differs":
>
> ```console verify=output
> $ python3 -c 'import ctypes, errno; libc = ctypes.CDLL(None, use_errno=True); r = libc.prctl(22, 1); print(r, errno.errorcode[ctypes.get_errno()])'
> -1 EINVAL
> ```
>
> (`22` is `PR_SET_SECCOMP` and `1` is `SECCOMP_MODE_STRICT`.)

## no_new_privs

Why does a filter matter for security? Imagine a harmless-looking program that installs a filter making `setuid` fail silently, and then starts a setuid-root program: the privileged program would run with a broken environment that it never expected. To rule out such tricks the kernel only lets an unprivileged process install a filter if it has first set the **no_new_privs** flag (or if it has `CAP_SYS_ADMIN`). Without it, the call fails with `EACCES`.

`no_new_privs` is a one-way switch: set with `prctl(PR_SET_NO_NEW_PRIVS, 1, 0, 0, 0)`, inherited across `fork` and `execve` and impossible to clear. Once it is set, `execve` stops granting privileges: the setuid and setgid bits no longer change the user or group ID, and file capabilities no longer add to the permitted set. `setpriv --no-new-privs` sets it for a command, and `sudo` notices:

```console verify=output exit=1
$ setpriv --no-new-privs sudo -n true
sudo: The "no new privileges" flag is set, which prevents sudo from running as root.
sudo: If sudo is running in a container, you may need to adjust the container configuration to disable the flag.
```

That second line points at a real-life problem: some container platforms set `no_new_privs` on every container (`--security-opt no-new-privileges`), and then `sudo` and every setuid helper inside stop working by design.

::exercise[no-new-privs]

## Writing a filter

A classic BPF program is an array of `struct sock_filter` instructions, with an accumulator `A` and the data the kernel supplies, a `struct seccomp_data`:

```text
struct seccomp_data {
    int   nr;                    /* the system call number */
    __u32 arch;                  /* AUDIT_ARCH_*: which architecture's numbering */
    __u64 instruction_pointer;
    __u64 args[6];               /* the six raw arguments */
};
```

Four macros build the instructions you need:

| Macro | Meaning |
|---|---|
| `BPF_STMT(BPF_LD \| BPF_W \| BPF_ABS, offsetof(struct seccomp_data, nr))` | load the 32-bit field at that offset into `A` |
| `BPF_JUMP(BPF_JMP \| BPF_JEQ \| BPF_K, value, jt, jf)` | compare `A` with `value`; skip `jt` instructions if equal, `jf` otherwise |
| `BPF_STMT(BPF_RET \| BPF_K, SECCOMP_RET_ALLOW)` | stop and return that verdict |
| `BPF_STMT(BPF_RET \| BPF_K, SECCOMP_RET_ERRNO \| EPERM)` | return `ERRNO` with errno `EPERM` in the low bits |

The kernel documentation insists: always check `arch` first. A 64-bit Arm or x86 machine may also run 32-bit programs with different syscall numbers, and a filter that compares only numbers could allow or refuse the wrong call. That's what the first three instructions in `filter.c` do. Then comes the part you write, as a pattern:

```text
        BPF_STMT(BPF_LD | BPF_W | BPF_ABS, offsetof(struct seccomp_data, nr)),
        BPF_JUMP(BPF_JMP | BPF_JEQ | BPF_K, SYS_getuid, 0, 1),   /* nr == getuid? */
        BPF_STMT(BPF_RET | BPF_K, SECCOMP_RET_ERRNO | (EPERM & SECCOMP_RET_DATA)),
        BPF_STMT(BPF_RET | BPF_K, SECCOMP_RET_ALLOW),            /* everything else */
```

If the call is `getuid`, the jump skips 0 instructions and the next line returns the error. Otherwise it skips 1 instruction and lands on the final `ALLOW`. The `prctl` calls at the end of the function set `no_new_privs` and then attach the program. The `SYS_…` constants come from `<sys/syscall.h>`, so the same source works on Arm and Intel.

> [!NOTE]
> Most real programs don't write BPF by hand. The **libseccomp** library offers a function per rule and generates the BPF for you, and container runtimes compile JSON profiles like Docker's the same way. libseccomp isn't installed in this image, which is why this lesson builds the filter from raw instructions: it's also the clearest way to see what the kernel runs.

::exercise[block-a-syscall]

## What seccomp can't do

seccomp is a **syscall** filter, which is both its strength and its limit:

- The filter sees the call number and the raw argument values, never what pointers point at. It can't tell *which file* `openat` is about, because the path is a pointer into the process's memory. The kernel documentation names the reason: BPF programs can't dereference pointers, which also rules out time-of-check-to-time-of-use races. Path-based rules belong to security modules such as AppArmor and Landlock, the topic of the next lesson.
- It subtracts, it never adds. A filter can take away `unshare`, but it can't give an unprivileged process more rights. Permissions and capabilities still apply to every call the filter allows.
- A broad allowlist protects little. Docker allows most of the 300+ calls to keep applications working, so seccomp there reduces the kernel's exposure rather than sealing the container.
- Inherited filters are permanent. Once a filter is in place, neither you nor root inside the container can lift it; only starting the process again with another profile can.

## What you learned

- seccomp runs a BPF filter before every system call. `Seccomp:` in `/proc/<pid>/status` is `0`, `1` (strict) or `2` (filter), and `Seccomp_filters:` counts the filters, including the one Docker installed.
- Verdicts are `KILL_PROCESS`, `KILL_THREAD`, `TRAP`, `ERRNO`, `USER_NOTIF`, `TRACE`, `LOG` and `ALLOW`; with several filters the most severe wins. Always check the architecture before comparing syscall numbers.
- Docker's default profile is an allowlist that fails other calls with `EPERM`: it blocks calls such as `keyctl`, and `personality` with `ADDR_NO_RANDOMIZE`, and adds `mount`, `unshare` and the like only for containers with `CAP_SYS_ADMIN`.
- An unprivileged process needs `no_new_privs` to install a filter; the flag turns off setuid, setgid and file capability gains for the process and its children.
- seccomp can't read pointer arguments such as file names, so it complements, but doesn't replace, capabilities and security modules.
