# sysctl and /proc/sys

The kernel has hundreds of knobs: how eagerly it swaps memory out, how many processes may exist, whether the machine forwards network packets, what the host is called. They're **kernel parameters**, and the kernel exposes each one as a file under `/proc/sys`. The `sysctl` command reads and writes those files, and a few text files make the settings survive a reboot. This lesson also explains something this container will keep telling you: *you can read the settings, but you can't change them*.

## Every parameter is a file

`/proc/sys` is a window into the running kernel, like the rest of `/proc`. The files in it hold one parameter each, grouped into directories. The kernel documentation lists them: `abi`, `fs` (filesystems), `kernel` (global kernel behaviour), `net` (networking), `sunrpc`, `user` (per-user-namespace limits) and `vm` (memory management), plus a few more.

```console verify=output
$ cat /proc/sys/kernel/ostype
Linux
```

`sysctl` does the same through names. The name is the path under `/proc/sys`, with dots instead of slashes, and both spellings work:

```console verify=output
$ sysctl kernel.ostype
kernel.ostype = Linux
$ sysctl kernel/ostype
kernel.ostype = Linux
$ sysctl -n kernel.ostype
Linux
```

`-n` (*values*) prints just the value, which is what you want in scripts. `-a` lists every parameter, and `-r` (`--pattern`) narrows that to a regular expression. With `-N` (*names*), only the names are printed:

```console verify=output
$ sysctl -N -a -r '^kernel\.os' | sort
kernel.osrelease
kernel.ostype
```

Look at `kernel.osrelease`: it's the same string as `uname -r`. `uname` reads these very values from the kernel.

Some parameters hold several values. They're separated by a tab (or a space) and you read them as one string:

```console verify=output
$ sysctl -n net.ipv4.ip_local_port_range | wc -w
2
```

That's the lowest and highest port number the kernel hands out for outgoing connections. When you compare values in scripts, remember that whitespace is part of the value.

::exercise[read-values]

## Changing a parameter, in theory

On an ordinary Linux machine, root changes a parameter in one of two equivalent ways. Both take effect immediately and last **until the next boot**:

```bash
sudo sysctl -w vm.swappiness=10
echo 10 | sudo tee /proc/sys/vm/swappiness
```

`-w` (*write*) sets `name=value`. The second form writes straight to the file, which is all `sysctl` does. (`echo 10 > /proc/sys/...` fails with *permission denied* even under `sudo`, because the redirection is done by your own shell, not by `sudo`; that's why the example pipes into `sudo tee`.)

Now try it here. A look at how `/proc/sys` is mounted explains what you're about to see:

```console verify=output
$ findmnt -n -o TARGET,OPTIONS /proc/sys | cut -d, -f1
/proc/sys ro
```

`/proc/sys` is mounted **read-only** inside the container. The container runtime asks for that: the OCI runtime specification has a `readonlyPaths` setting whose own example is `["/proc/sys"]`, and Docker uses it by default (along with masking files like `/proc/kcore`). Even root, with all its capabilities, is writing into a read-only mount:

```console verify=output exit=1
$ echo 17 | sudo tee /proc/sys/vm/swappiness 2>&1 >/dev/null
tee: /proc/sys/vm/swappiness: Read-only file system
```

(In `2>&1 >/dev/null` the order matters: stderr is first pointed at where stdout goes now, then stdout is thrown away, so only `tee`'s error message is left on screen.)

And `sysctl -w` behaves in a way that deserves a warning:

```console verify=output
$ sudo sysctl -w vm.swappiness=17 2>/dev/null; echo "exit status: $?"
vm.swappiness = 17
exit status: 0
```

Look closely: `sysctl` printed `vm.swappiness = 17` and exited with status 0, as if it had worked. Without `2>/dev/null` you'd also see a line on stderr that says `sysctl: setting key "vm.swappiness", ignoring: Read-only file system`. That word **ignoring** is the only sign. `sysctl` echoes the value you asked for, not the value the kernel holds, and treats a read-only `/proc/sys` as something to skip rather than a failure. So **after any write, read the value back**:

```console verify=output
$ sysctl -n vm.swappiness | grep -qx 17 || echo "still not 17"
still not 17
```

> [!WARNING]
> A script that checks `sysctl -w`'s exit status can't tell success from "ignored". Read the parameter back with `sysctl -n` when it matters. The same goes for `sysctl -p` and `sysctl --system`, which print every `name = value` they *tried* to apply.

> [!LIMITATION]
> No parameter can be changed from inside this container, not even the namespaced ones in the next section. The shared kernel's settings are the VM's, and every other container would feel the change. You can still read all of them, and the rest of this lesson shows how settings are *stored* and *ordered*, which you can check in files.

## Namespaced or global

Why does the runtime protect `/proc/sys` so firmly? Because most parameters are **global**: there is one value for the whole kernel. `vm.swappiness` changes how every process on the VM, in every container, is swapped; `kernel.sysrq` controls a key combination for the machine; `fs.file-max` is the system-wide limit of open files. If a container could write them, it would be changing the shared machine.

A few parameters are **namespaced**: each namespace has its own copy, so a container can change *its* value without touching anybody else's. The manual pages for the namespaces name them:

| Namespace | Parameters | Source |
|---|---|---|
| UTS (host and domain name) | `kernel.hostname`, `kernel.domainname` | `uts_namespaces(7)` |
| IPC (System V and POSIX message queues) | `kernel.msgmax`, `msgmnb`, `msgmni`, `sem`, `shmall`, `shmmax`, `shmmni`, `shm_rmid_forced`, and everything under `fs.mqueue.` | `ipc_namespaces(7)` |
| Network | "various files under `/proc/sys/net`", for example `net.ipv4.ip_forward` | `network_namespaces(7)` |

You've already seen the first kind at work. The host name belongs to the container, not to the VM, and `sysctl` shows that same per-container value:

```console verify=output
$ [ "$(sysctl -n kernel.hostname)" = "$(hostname)" ] && echo same
same
```

Docker uses exactly this split. Its `docker run --sysctl` flag "sets namespaced kernel parameters (sysctls) in the container", and the manual says which ones it accepts: the IPC `kernel.*` parameters, `fs.mqueue.*` and `net.*`. It adds: "Not all sysctls are namespaced. Docker does not support changing sysctls inside of a container that also modify the host system." The value is applied while the container is being created, before `/proc/sys` becomes read-only. From your Mac's terminal:

```bash
docker run --rm --sysctl net.ipv4.ip_forward=1 ubuntu:24.04 sysctl net.ipv4.ip_forward
```

That's also the answer to "how do I set a sysctl in a container?": **at creation time, with `--sysctl`**, and only for the namespaced ones. For a global parameter you change the VM or host, not the container.

::exercise[scope-sort]

## Making settings persistent

A value written with `sysctl -w` disappears at reboot. To keep it, write it into a configuration file that the system applies during boot. On Ubuntu that's `systemd-sysctl.service`, which reads `sysctl.d(5)` files; you can apply the same files by hand with `sysctl --system`.

### The file format

A file is a list of `name = value` lines. The rules from `sysctl.d(5)`:

- empty lines and lines whose first non-blank character is `#` or `;` are ignored;
- either `/` or `.` separates the parts of a name, so `kernel.domainname=foo` and `kernel/domainname=foo` mean the same;
- spaces around `=` are fine;
- a value can contain spaces (`kernel.printk = 4 4 1 7`);
- a name prefixed with `-` marks a setting whose failure is ignored (`-net.ipv4.some_optional_setting = 1`).

Here's a fragment, as you'd write it:

```text
# Prefer keeping program memory over file cache
vm.swappiness = 10
; the same thing with slashes would be: vm/swappiness = 10
net.core.somaxconn = 1024
```

### Where files live, and who wins

Files are read from several directories. `sysctl.d(5)` lists `/etc/sysctl.d`, `/run/sysctl.d`, `/usr/local/lib/sysctl.d` and `/usr/lib/sysctl.d`; the `sysctl(8)` command also reads `/lib/sysctl.d` and `/etc/sysctl.conf`. Two rules decide everything:

1. **Same name, one file.** If the same file name exists in several directories, the first directory in the list above wins and the others are ignored completely. So `/etc` overrides `/run`, which overrides `/usr/lib`. A package ships its defaults in `/usr/lib/sysctl.d`; the administrator replaces a whole file by placing one with the same name in `/etc/sysctl.d`.
2. **Sorted by name, last one wins.** All the remaining files are sorted by **file name**, whatever directory they're in, and applied in that order. If two files set the same key, "the entry in the file with the lexicographically latest name will take precedence." That's why file names start with a two-digit number: `10-` goes early, `99-` goes last.

To ignore a vendor file entirely, the manual recommends a symlink to `/dev/null` with the same name in `/etc/sysctl.d`.

You can see the order the system uses. `systemd-sysctl --cat-config` prints every file it will read, in order, and the header lines show where each came from. These are the last three:

```console verify=output
$ /usr/lib/systemd/systemd-sysctl --cat-config | grep -E '^# /(etc|run|usr)/(lib/)?sysctl\.d/' | grep -v kb- | tail -n 3
# /usr/lib/sysctl.d/50-pid-max.conf
# /usr/lib/sysctl.d/99-protect-links.conf
# /etc/sysctl.d/99-sysctl.conf
```

The `/usr/lib` file `99-protect-links.conf` sorts *before* the `/etc` file `99-sysctl.conf`, so the two directories are interleaved by name. And `99-sysctl.conf` is special on Ubuntu:

```console verify=output
$ readlink /etc/sysctl.d/99-sysctl.conf
../sysctl.conf
```

It's a link to the old-style `/etc/sysctl.conf`. `systemd-sysctl` doesn't read that file by itself; the link brings it into the sorted list, last. Ubuntu's own `sysctl --system` reads `/etc/sysctl.conf` too, which is why it shows it twice:

```console verify=output
$ sudo sysctl --system 2>/dev/null | grep '^\* Applying' | grep -v kb- | tail -n 2
* Applying /etc/sysctl.d/99-sysctl.conf ...
* Applying /etc/sysctl.conf ...
```

> [!TIP]
> Don't edit the files in `/usr/lib/sysctl.d`: a package update replaces them. Put your own settings into `/etc/sysctl.d/NN-something.conf` with an `NN` that sorts after any file you want to override, and apply them without rebooting with `sudo sysctl --system`.

Notice also what the system files *claim*. The magic-SysRq file asks for one value:

```console verify=output
$ grep '^kernel.sysrq' /etc/sysctl.d/10-magic-sysrq.conf
kernel.sysrq = 176
```

but `sysctl kernel.sysrq` shows what the running kernel actually has, and it's different (it was `1` on the VM this lesson was written on): nothing has applied that file here, and nothing inside the container can. Configuration files are *intent*; `/proc/sys` is *state*. A parameter that a boot-time file can't set (the module wasn't loaded yet, say) just stays at its default, so check the state, not the file.

Your turn. A "vendor" file has been installed in `/usr/lib/sysctl.d`, and you need two settings to be in force after the next boot.

::exercise[persist-and-win]

## What you learned

- Every kernel parameter is a file under `/proc/sys`; `sysctl` uses dotted names for the same paths (`vm.swappiness` is `/proc/sys/vm/swappiness`), `-n` prints bare values, `-a` lists everything and `-w` writes.
- In a container, `/proc/sys` is mounted read-only. `sysctl -w` then prints the value you asked for, says "ignoring" on stderr and still exits 0, so always read a value back.
- Global parameters (`vm.*`, most of `kernel.*` and `fs.*`) belong to the whole kernel; the UTS, IPC and network ones are per namespace, and Docker lets you set them only at creation with `--sysctl`.
- Persistent settings live in `*.conf` files: `name = value` lines in `/etc/sysctl.d`, `/run/sysctl.d` and `/usr/lib/sysctl.d`. Same file name in a higher-priority directory replaces the whole file; otherwise files are applied in name order and the last one wins.
