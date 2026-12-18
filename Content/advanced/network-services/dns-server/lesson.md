# Running a DNS server

Every name you type, from `www.example.com` to a database host on a private network, is turned into an address by DNS. In this lesson you run a small DNS server of your own with **dnsmasq**, give it a zone called `lab.test`, publish the common record types, and query it with `dig`, the tool DNS administrators use to see exactly what a server answers.

## Authoritative and recursive servers

DNS servers come in two roles, and it helps to keep them apart:

- An **authoritative** server holds the records of a **zone**, such as `lab.test`, and answers questions about it from its own data. It doesn't look anything up elsewhere.
- A **recursive resolver** (your provider's resolver, `1.1.1.1`, or the stub resolver on your laptop) answers *any* question by asking around: the root servers say who is responsible for `test.`, those say who holds `lab.test`, and so on, until it reaches an authoritative server. It then caches the answer.

That chain works by **delegation**: the parent zone publishes NS records that name the servers of the child zone. Every zone starts with an **SOA** (*start of authority*) record naming its primary server, a contact address, a serial number that increases with each change, and timers, including how long resolvers may cache a "no such name" answer. And every record carries a **TTL** (*time to live*): the number of seconds a resolver may keep it in its cache before asking again.

dnsmasq is a small server that can play both parts: it answers names from its configuration, and forwards everything else to upstream resolvers. Today you use it purely as the authority for `lab.test`.

> [!NOTE]
> `.test` is a special-use name (RFC 6761): registrars may not hand out names under it, so `lab.test` can never clash with a real domain.

## Starting your server

Your lesson folder contains `lab.conf`, a starting configuration. Read it with `cat ~/lessons/dns-server/lab.conf`. Each line is a long option without its leading `--`:

```text
port=5353
listen-address=127.0.0.1
bind-interfaces
no-resolv
no-hosts
local=/lab.test/
host-record=router.lab.test,10.0.0.1
```

- `port=5353` moves the server off the standard DNS port 53, so it can't get in the way of anything else.
- `listen-address=127.0.0.1` with `bind-interfaces` makes it listen on that one address only. (Without `bind-interfaces`, dnsmasq binds to every address and filters the requests itself.)
- `no-resolv` stops it reading `/etc/resolv.conf`, so it has no upstream servers to forward to; `no-hosts` stops it serving the names in `/etc/hosts`.
- `local=/lab.test/` declares `lab.test` as local: names in it are answered from this server's data only and are never forwarded.
- `host-record=` publishes a name with an address.

`dnsmasq --test` checks the syntax without starting anything. Then start it as root (it reads the file and opens the port, then drops its privileges to `nobody`):

```console verify=output
$ dnsmasq --test --conf-file=$HOME/lessons/dns-server/lab.conf
dnsmasq: syntax check OK.
$ sudo dnsmasq --conf-file=$HOME/lessons/dns-server/lab.conf
$ dig @127.0.0.1 -p 5353 +short router.lab.test
10.0.0.1
```

`dig @server` asks that server directly instead of your normal resolver, `-p` gives the port, and `+short` prints only the answer.

> [!WARNING]
> Write `$HOME`, not `~`, in `--conf-file=$HOME/...`. bash only expands `~` at the start of a word (or after `=` in a variable assignment), so `--conf-file=~/...` reaches dnsmasq with a literal `~`, and it can't find the file.

## Reading dig's answer

Without `+short`, `dig` prints the whole response. Two parts matter most: the **answer section** and the **header flags**.

```console verify=output
$ dig @127.0.0.1 -p 5353 +noall +answer router.lab.test
router.lab.test.	0	IN	A	10.0.0.1
$ dig @127.0.0.1 -p 5353 router.lab.test | grep '^;; flags'
;; flags: qr aa rd ra; QUERY: 1, ANSWER: 1, AUTHORITY: 0, ADDITIONAL: 1
```

An answer line reads: name, **TTL** (here 0 seconds), class `IN` (internet), type `A`, data. Among the flags, `qr` marks a response and `aa` means **authoritative answer**: the server answered from its own data. `rd` (*recursion desired*) was set by `dig`, and `ra` says the server offers recursion.

The status line tells "no such name" apart from "not my business":

```console verify=output
$ dig @127.0.0.1 -p 5353 nothere.lab.test | grep -o 'status: [A-Z]*'
status: NXDOMAIN
$ dig @127.0.0.1 -p 5353 example.com | grep -o 'status: [A-Z]*'
status: REFUSED
$ dig @127.0.0.1 -p 5353 +short -x 10.0.0.1
router.lab.test.
```

`NXDOMAIN` means the name doesn't exist, an answer the server can give because `lab.test` is local. `example.com` is refused because this server has nowhere to forward it. `-x` makes a **reverse lookup**: `dig` asks for the PTR record of `1.0.0.10.in-addr.arpa`, and `host-record` created that record along with the address.

## Changing the configuration

dnsmasq reads its configuration file **only at startup**. `SIGHUP` clears its cache and re-reads `/etc/hosts` and some other data files, but not the configuration. After each edit, test and restart:

```bash
dnsmasq --test --conf-file=$HOME/lessons/dns-server/lab.conf
sudo pkill -x dnsmasq
sudo dnsmasq --conf-file=$HOME/lessons/dns-server/lab.conf
```

Forgetting the restart is the most common reason a new record "doesn't work". If dnsmasq refuses to start with `failed to create listening socket ... Address in use`, an old copy is still running.

There are two ways to publish an address, and they behave differently:

| Option | What it answers |
|---|---|
| `host-record=www.lab.test,10.0.0.80` | A (and AAAA) for exactly that name, **plus** the PTR record for reverse lookups |
| `address=/www.lab.test/10.0.0.80` | that address for the name **and every name below it**, forward queries only |

`address=` is meant for catching whole domains (pointing an advertising domain at a dead end, for instance). For real hosts, use `host-record=`.

::exercise[a-record]

## More record types

| Record | dnsmasq option | Meaning |
|---|---|---|
| CNAME | `cname=shop.lab.test,www.lab.test` | `shop` is another name for `www`; resolvers then look up `www` |
| MX | `mx-host=lab.test,mail.lab.test,10` | mail for `@lab.test` goes to `mail.lab.test`; the lowest preference number is tried first |
| TXT | `txt-record=lab.test,"v=spf1 mx -all"` | free text; used for SPF, domain verification and more |

Query a type by naming it after the name: `dig @127.0.0.1 -p 5353 lab.test MX`.

dnsmasq has one restriction on CNAMEs: the target must be a record it knows itself, from `host-record` or `/etc/hosts`. Point a CNAME at a name that only exists through `address=`, and the CNAME comes back with no address after it.

::exercise[alias-and-mail]

## TTLs

dnsmasq gives its local records a TTL of **0** unless you set `local-ttl=`, which tells resolvers not to cache them at all. That's convenient while you're changing things, but it means every lookup comes back to your server. Production zones use minutes to hours. The trade-off is the same everywhere: a long TTL means less load and faster answers, a short TTL means changes reach everyone sooner. Before moving a service to a new address, administrators lower the TTL a day ahead.

::exercise[txt-and-ttl]

## How the rest of the world would find you

Nobody else would ever ask your server about `lab.test`, because nothing points there. On the internet, the parent zone's servers would hold NS records delegating `lab.test` to your server, and every resolver would follow them. Inside an organisation, a resolver is often told directly where a private zone lives, which dnsmasq calls `server=/domain/address`. Start a second dnsmasq on `127.0.0.2` (any `127.x.x.x` address reaches this machine) as a forwarding resolver for `lab.test`:

```console verify=output
$ sudo dnsmasq --listen-address=127.0.0.2 --bind-interfaces --no-resolv --no-hosts --pid-file=/run/ns-forwarder.pid --server=/lab.test/127.0.0.1#5353
$ dig @127.0.0.2 +short router.lab.test
10.0.0.1
```

`dig` asked `127.0.0.2` on the standard port 53. That server holds no records at all: it forwarded the question to `127.0.0.1#5353`, your authoritative server, and passed the answer back (caching it for the TTL). `sudo pkill -x dnsmasq` stops both copies.

> [!LIMITATION]
> This environment has no internet connection, so you can't follow a real delegation from the root servers. On a connected machine, `dig +trace www.example.com` shows every step, from the root servers down to the authoritative server.

## What you learned

- Authoritative servers answer for their own zones; recursive resolvers find answers by following delegations (NS records) and cache them for each record's TTL. Each zone starts with an SOA record.
- dnsmasq serves records from its configuration: `host-record`, `cname`, `mx-host` and `txt-record`, with `local=` keeping a zone local and `local-ttl` setting the TTL.
- dnsmasq reads its configuration only at startup, so test with `--test` and restart after every change.
- `dig @server -p port name type` asks one server directly; `+short`, `+noall +answer`, the `aa` flag and the status (`NXDOMAIN`, `REFUSED`) tell you what it really said.
