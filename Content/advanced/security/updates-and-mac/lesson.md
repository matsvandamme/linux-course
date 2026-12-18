# Updates and mandatory access control

Most successful attacks use vulnerabilities that were fixed months earlier, on machines that never installed the fix. And when a program does get exploited, what the attacker can reach depends on what that program was allowed to touch. This lesson covers both lines of defence: keeping a system patched automatically, and **mandatory access control** (AppArmor on Ubuntu, SELinux on Red Hat), which confines programs even when they run as root.

## Where security fixes come from

Ubuntu publishes updates in separate archive **pockets**, listed in `/etc/apt/sources.list.d/ubuntu.sources`:

```console verify=output
$ grep -h '^Suites' /etc/apt/sources.list.d/ubuntu.sources
Suites: noble noble-updates noble-backports
Suites: noble-security
```

| Pocket | Contents |
|---|---|
| `noble` | the release as it shipped, never changed afterwards |
| `noble-security` | security fixes, published with a Ubuntu Security Notice (USN) |
| `noble-updates` | bug fixes, plus copies of the security fixes |
| `noble-backports` | newer versions of selected software, not installed by default |

Security fixes are *backported*: Ubuntu patches the version it shipped instead of jumping to a new upstream release, so the version number changes only in its Ubuntu suffix. `apt-cache policy openssl` shows the installed version and which pockets offer it; `apt list --upgradable` lists what's waiting after `sudo apt update`.

> [!NOTE]
> This course doesn't assume internet access, so you won't run `apt update` or `apt upgrade` here. The configuration below is what matters.

## Unattended upgrades

The `unattended-upgrades` package installs updates automatically, by default only from the release and its security pocket. It's installed on Ubuntu Server, but not in this container. Two layers of APT configuration drive it:

1. **Whether to run at all.** A daily job (`apt.systemd.daily`, started by systemd timers) reads `APT::Periodic` settings. The package ships them in `/etc/apt/apt.conf.d/20auto-upgrades`:

   ```text
   APT::Periodic::Update-Package-Lists "1";
   APT::Periodic::Unattended-Upgrade "1";
   ```

   The value is an interval in days: `"1"` means daily, `"0"` means never.

2. **What to install.** `/etc/apt/apt.conf.d/50unattended-upgrades` holds the policy. Its active lines, as shipped for 24.04, are:

   ```text
   Unattended-Upgrade::Allowed-Origins {
   	"${distro_id}:${distro_codename}";
   	"${distro_id}:${distro_codename}-security";
   	"${distro_id}ESMApps:${distro_codename}-apps-security";
   	"${distro_id}ESM:${distro_codename}-infra-security";
   };
   Unattended-Upgrade::Package-Blacklist {
   };
   Unattended-Upgrade::DevRelease "auto";
   ```

   `Allowed-Origins` lists origin:pocket pairs (`Ubuntu:noble-security` once the variables are filled in). The ESM lines only matter with Ubuntu Pro. `Package-Blacklist` names packages never to upgrade automatically. Commented-out options in the same file include `Unattended-Upgrade::Automatic-Reboot "false";` (reboot by itself when an update needs it), `Remove-Unused-Dependencies` and `Mail` (send a report). Its README recommends putting your own changes in a file that sorts *later*, such as `52unattended-upgrades-local`, so package upgrades never conflict with your edits. On a real server, `sudo unattended-upgrade --dry-run --debug` shows what would happen, and the log lives in `/var/log/unattended-upgrades/`.

### How APT reads its configuration

APT reads every file in `/etc/apt/apt.conf.d/` in alphanumeric order, and when two files set the same option, **the later one wins**. That's the opposite of sshd, where the first value wins. `apt-config dump` prints the merged result, the APT equivalent of `sshd -T`:

```console verify=output
$ apt-config dump | grep Periodic
APT::Periodic "";
APT::Periodic::Enable "0";
```

`APT::Periodic::Enable "0"` switches the whole daily job off, whatever the other settings say. It comes from a file the Ubuntu container image adds, because containers aren't supposed to update themselves:

```console verify=output
$ grep -rl 'Periodic' /etc/apt/apt.conf.d/
/etc/apt/apt.conf.d/docker-disable-periodic-update
```

Note how the file name sorts: digits come before letters, so a `20…` or `99…` file is read *before* `docker-…` and can't override it.

::exercise[auto-upgrades]

## DAC and MAC

The permissions you know (owner, group, mode bits, ACLs) are **discretionary access control (DAC)**: the owner of a file decides who may use it, and root bypasses it all. If an attacker takes over a web server process running as root, DAC no longer stops anything.

**Mandatory access control (MAC)** adds a second, system-wide policy written by the administrator, which even root and file owners can't override. A request must pass **both** DAC and MAC. On Linux, MAC is implemented by Linux Security Modules (LSMs): Ubuntu and Debian use **AppArmor**, Red Hat, Fedora and their relatives use **SELinux**.

## AppArmor

AppArmor confines programs by **path**: a profile lists the files a program may access and how, the capabilities it may use, and what it may run. Programs without a profile are *unconfined* and only DAC applies. Profiles live in `/etc/apparmor.d/`, one file per program, named after its path with dots instead of slashes (`usr.bin.tcpdump` for `/usr/bin/tcpdump`).

### Anatomy of a profile

```text
abi <abi/4.0>,
include <tunables/global>

profile sec-report /usr/local/bin/sec-report flags=(complain) {
  include <abstractions/base>

  /usr/local/bin/sec-report r,
  /usr/bin/bash ix,
  /etc/hostname r,
  /var/log/sec-report.log w,

  deny /etc/shadow r,
}
```

- `abi` names the policy feature set the profile was written for; `include <tunables/global>` defines variables such as `@{HOME}` and `@{PROC}`.
- `profile NAME PATH` names the profile and attaches it to the executable at that path. `flags=(complain)` sets the mode; without flags it's enforce mode.
- `include <abstractions/base>` pulls in rules almost every program needs (shared libraries, `/dev/null`, locales).
- A file rule is a path (globs allowed: `*` within a directory, `**` across directories) and permissions: `r` read, `w` write, `a` append, `m` map as executable, `k` lock, `l` link. Execute permissions say what profile the new program runs under: `ix` *inherits* this profile, `px` switches to the program's own profile, `ux` runs it unconfined.
- `deny` rules forbid explicitly, even if another rule allows.
- **Every rule ends with a comma.** A missing comma is the most common syntax error.

### Modes

| Mode | Behaviour |
|---|---|
| **enforce** | the default: anything the profile doesn't allow is refused (`EACCES`/`EPERM`) and logged |
| **complain** | violations are allowed but logged, which is how you develop a profile; explicit `deny` rules still apply |

`aa-status` lists the loaded profiles per mode. `aa-complain` and `aa-enforce` (package `apparmor-utils`) switch a profile's mode; by hand, you add or remove `flags=(complain)` and reload the profile with `sudo apparmor_parser -r /etc/apparmor.d/<file>`. Profile messages go to the kernel log (`journalctl -k`, or `/var/log/kern.log` and `audit.log`) as `apparmor="DENIED"` or `apparmor="ALLOWED"`.

> [!LIMITATION]
> Docker Desktop's Linux VM doesn't run AppArmor, so nothing here can be confined or loaded into the kernel:
>
> - `aa-status` reports `apparmor not present.` and `/sys/module/apparmor` doesn't exist;
> - `apparmor-utils` (`aa-complain`, `aa-enforce`, `aa-logprof`) isn't installed.
>
> What does work is the compiler. `apparmor_parser` has two options for exactly this case: `-Q` (`--skip-kernel-load`) does everything except load the profile, and `-K` (`--skip-cache`) skips the binary cache. Together they're a syntax check that works anywhere.

```console verify=output
$ apparmor_parser -Q -K /etc/apparmor.d/lsb_release
Cache read/write disabled: interface file missing. (Kernel needs AppArmor 2.4 compatibility patch.)
```

The line it prints is a warning that there's no AppArmor in the kernel to cache for; the exit status, 0, is what says the profile is valid. On a syntax error, `apparmor_parser` names the file and the line and exits 1.

::exercise[fix-profile]

## SELinux, for Red Hat readers

SELinux takes a different approach to the same goal. Instead of paths, it labels **every** process and file with a **security context** of the form `user:role:type:level`, for example `system_u:object_r:httpd_sys_content_t:s0` on files under `/var/www/html`. The policy is mostly *type enforcement*: rules say which process types (called *domains*, such as `httpd_t` for the web server) may do what to which object types. `ls -Z` and `ps -eZ` show the contexts, and moving a file keeps its old label, which is a classic source of "permission denied" on RHEL (`restorecon` fixes the label).

SELinux has three states: **enforcing** (policy enforced and denials logged), **permissive** (nothing refused, but denials still logged, like AppArmor's complain mode) and **disabled**. `getenforce` shows the mode, `setenforce 0` or `1` switches between permissive and enforcing until the next reboot, and `/etc/selinux/config` sets it permanently. Red Hat strongly discourages disabling SELinux: a disabled system stops labelling new files, which makes turning it back on hard. When something is denied, the fix is a label or a boolean (`setsebool`), not switching SELinux off.

## What you learned

- Ubuntu ships security fixes in the `-security` pocket; `unattended-upgrades` installs them automatically, driven by `APT::Periodic` settings and the policy in `50unattended-upgrades`.
- APT reads `apt.conf.d` in alphanumeric order and the last value wins; `apt-config dump` shows the result.
- DAC lets owners decide; MAC adds an administrator's policy that even root can't bypass.
- AppArmor profiles confine programs by path; every rule ends in a comma, complain mode logs instead of refusing, and `apparmor_parser -Q -K` checks a profile's syntax.
- SELinux labels everything with contexts and runs enforcing or permissive (`getenforce`, `setenforce`).
