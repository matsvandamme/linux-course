# Name resolution

Nobody types `172.18.0.2`. You type `peer`, or `www.course.test`, and something turns the name into an address before a single packet leaves. That something is not one program but a chain: a configuration file decides which sources to ask, and in which order. In this lesson you'll follow that chain, query DNS servers directly with `dig`, and learn why two tools can give different answers for the same name.

## Who answers: nsswitch.conf

Programs don't talk to DNS themselves. They call the C library (`getaddrinfo()` in glibc), and glibc's **Name Service Switch** reads `/etc/nsswitch.conf` to decide where to look. The `hosts:` line is the one for host names:

```console verify=output
$ grep '^hosts:' /etc/nsswitch.conf
hosts:          files dns
```

The sources are tried left to right until one finds the name:

1. **`files`**: the local file `/etc/hosts`.
2. **`dns`**: the DNS servers listed in `/etc/resolv.conf`.

Other systems may list more sources, such as `mdns4_minimal` (names on the local network, from Avahi) or `resolve` (systemd-resolved, in the last lesson of this module). Each word is a module, `libnss_NAME.so`, and bracketed parts such as `[NOTFOUND=return]` are actions that can stop the search early. This container keeps it simple.

## /etc/hosts: the local table

`/etc/hosts` is the oldest name service: a plain text file with one line per address, giving the address, the canonical name and optional aliases, separated by spaces or tabs. `#` starts a comment.

```bash
cat /etc/hosts
```

Docker wrote this file when the container started: `localhost` for `127.0.0.1` and `::1`, a few IPv6 multicast names, and a last line mapping this container's own address to its host name, `linuxcourse`.

`getent` asks the Name Service Switch exactly the way programs do, so it's the right tool to test what a program will see. `getent hosts NAME` looks a name up, and given an address it looks the name up the other way:

```console verify=output
$ getent hosts 127.0.0.1
127.0.0.1       localhost
```

Because `files` comes first, an entry in `/etc/hosts` wins over DNS. That makes the file handy for testing a website on a new server before DNS points at it, and dangerous when a forgotten entry silently overrides the real address.

### Editing /etc/hosts

The file belongs to root, so you need `sudo`. Two mistakes are worth knowing:

- `sudo echo "…" >> /etc/hosts` fails with *Permission denied*: the `>>` redirection is done by *your* shell, as you, before `sudo` even starts. Let a root process do the writing instead: `echo "…" | sudo tee -a /etc/hosts`, where `tee -a` appends.
- `sudo sed -i …` fails here with *Device or resource busy*. `sed -i` writes a new file and renames it over the old one, but in a container `/etc/hosts` is a single file mounted in by Docker (you'll see the evidence in the last lesson of this module), and a mount point can't be replaced by a rename. `sudoedit /etc/hosts`, `tee` and editors that write in place all work.

## /etc/resolv.conf and Docker's DNS server

When `/etc/hosts` doesn't know a name, the `dns` source asks the servers in `/etc/resolv.conf`:

```console verify=output
$ grep -E '^(nameserver|options)' /etc/resolv.conf
nameserver 127.0.0.11
options ndots:0
```

- **`nameserver`** is a DNS server to query. Up to three can be listed; they're tried in order when one doesn't answer.
- **`search`**, when present, lists domains to append to short names, so that with `search example.com`, a lookup of `intranet` also tries `intranet.example.com`.
- **`options ndots:0`** controls when a name counts as complete. The default is 1: a name with at least one dot is first tried as it is, before the search list.

`127.0.0.11` is **Docker's embedded DNS server**. Every container on a user-defined Docker network gets it. It answers for the names of the other containers on the same network and their network **aliases** (that's how `peer` resolves), and forwards every other question to the DNS servers of the host, your Mac. Read the comment lines at the top of the file too: Docker generated it, and says so.

> [!NOTE]
> Look for it with `ss -tuln`: nothing listens on port 53. Docker's server listens on two random high ports on `127.0.0.11`, and NAT rules inside the container's network namespace redirect port 53 to them.

## getent versus dig

Try the name of the website on the peer:

```console verify=output exit=2
$ getent hosts www.course.test
```

No output, and exit status 2, which `getent` uses for *not found*. Neither `/etc/hosts` nor Docker's DNS server knows the zone `course.test`. It lives on a different DNS server, run by the peer (dnsmasq on port 53), which isn't in `resolv.conf`.

`dig` is a DNS client. It doesn't use the Name Service Switch at all: it builds DNS queries itself and sends them to the servers in `/etc/resolv.conf`, or to the one you name with `@server`. So `dig` can ask the peer directly:

```bash
dig @peer www.course.test +short
```

That prints the peer's address. The difference matters in both directions: `dig` never reads `/etc/hosts`, so an entry there changes what programs see without changing what `dig` sees. When a name "works with dig but not in the browser", or the other way round, compare `getent hosts NAME` with `dig NAME`.

::exercise[hosts-entry]

## Record types

A DNS zone holds **resource records**, each with a name, a time to live in seconds (how long others may cache it), a class (`IN`, internet) and a type:

| Type | Holds | Example |
|---|---|---|
| `A` | An IPv4 address | `www.course.test` → the peer's address |
| `AAAA` | An IPv6 address | none in this zone |
| `CNAME` | An alias: "this name is really that name" | `mail.course.test` → `www.course.test` |
| `MX` | A mail server for the domain, with a preference (lowest is tried first) | `course.test` → `10 mail.course.test.` |
| `TXT` | Free text, used for SPF, domain verification and notes | |
| `NS` | The name servers responsible for a zone | |
| `PTR` | Reverse lookup: address → name, under `in-addr.arpa` | |

`dig` asks for an `A` record unless you name a type after the domain. **`+short`** prints only the data of the answer:

```console verify=output
$ dig @peer course.test MX +short
10 mail.course.test.
$ dig @peer course.test TXT +short
"v=course1 welcome to the course.test zone"
$ dig @peer mail.course.test +short | head -n 1
www.course.test.
```

The trailing dot marks a **fully qualified** name: it ends at the DNS root, so nothing gets appended to it. Asking for `mail.course.test` returns the CNAME first, followed by the `A` record of its target; `+noall +answer` shows the whole records, with TTL, class and type:

```bash
dig @peer mail.course.test +noall +answer
```

Reverse lookups have a shortcut, `-x`, which builds the `in-addr.arpa` name for you. Docker's server answers reverse lookups for the containers it knows:

```bash
dig -x "$(getent hosts peer | awk '{ print $1 }')" +short
```

## Reading dig's full output

Without `+short`, `dig` shows the whole DNS message:

```bash
dig @peer course.test MX
```

- The **header** line has the **`status`**: `NOERROR` (it worked), `NXDOMAIN` (the name doesn't exist) or `SERVFAIL` (the server couldn't answer). The **flags** follow: `qr` marks a response, `aa` an *authoritative answer* from the server that owns the zone, `rd` *recursion desired* (asked by dig) and `ra` *recursion available* (offered by the server). The counts say how many records each section holds.
- **QUESTION SECTION** repeats what you asked.
- **ANSWER SECTION** holds the records that answer it.
- **AUTHORITY** and **ADDITIONAL** sections, when present, name the responsible servers and add helpful extras. (The `OPT PSEUDOSECTION` is EDNS, an extension that lets DNS messages grow beyond 512 bytes.)
- The footer shows the query time and the **SERVER** that answered, which is the first thing to check when answers surprise you.

```console verify=output
$ dig @peer course.test MX | grep -A1 -E '^;; (QUESTION|ANSWER) SECTION'
;; QUESTION SECTION:
;course.test.			IN	MX
--
;; ANSWER SECTION:
course.test.		0	IN	MX	10 mail.course.test.
$ dig @peer nothere.course.test | grep -o 'status: [A-Z]*'
status: NXDOMAIN
```

Asking for a type a name doesn't have is different from asking for a name that doesn't exist: `dig @peer www.course.test AAAA` returns `NOERROR` with zero answers. And `dig @peer course.test NS` returns no NS record at all: dnsmasq answers for the zone it's told about, but isn't a full authoritative server publishing NS and SOA records the way BIND would.

::exercise[mx-target]

## What you learned

- glibc's Name Service Switch follows the `hosts:` line of `/etc/nsswitch.conf`; here that's `/etc/hosts` first, then DNS.
- `/etc/resolv.conf` lists the DNS servers; in a container on a Docker network that's the embedded server `127.0.0.11`, which knows the other containers' names and forwards the rest.
- `getent hosts` shows what programs see; `dig` speaks DNS directly, ignores `/etc/hosts`, and can ask any server with `@server`.
- Records have types (`A`, `AAAA`, `CNAME`, `MX`, `TXT`, `NS`, `PTR`); `+short` prints just the data, and the full output's status, flags and sections explain the answer.
