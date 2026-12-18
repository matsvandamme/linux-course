# Troubleshooting connectivity

"It doesn't work" is the most common network report and the least useful one. A connection passes through several layers, and each layer fails in its own recognisable way. If you test them in order, from the cable up to the application, you find the broken one in a few commands instead of guessing.

## Work through the layers

| Layer | Question | Tool |
|---|---|---|
| Link | Is the interface up? | `ip -br link` |
| IP | Do I have an address? | `ip -br addr` |
| Route | Do I know where to send packets for that address? | `ip route get <address>` |
| DNS | Does the name resolve to an address? | `getent hosts <name>`, `dig` |
| Reachability | Does the host answer at all? | `ping`, `tracepath`, `mtr` |
| Port | Is something listening on the port? | `nc -zv <host> <port>` |
| Application | Does the service answer correctly? | `curl -v`, the service's logs |

Try the first rows on the peer:

```bash
ip -br link show eth0
ip -br addr show eth0
ip route get "$(getent hosts peer | awk '{ print $1 }')"
```

`eth0` should be `UP`, it should have an address such as `172.19.0.3/16`, and `ip route get` should say the peer is reached directly `dev eth0`, with no `via` a gateway, because it's on the same network. Ask the same about an outside address, `ip route get 203.0.113.5`, and the answer goes `via` the gateway, Docker's bridge (`172.19.0.1` or similar). Addresses vary from lab to lab, which is why they aren't printed here.

`getent hosts` resolves a name the way ordinary programs do, through the C library and `/etc/nsswitch.conf`: `/etc/hosts` first, then DNS. `dig` and `host` ask a DNS server directly and skip `/etc/hosts`. When the two disagree, that's your clue.

## ping: does the host answer?

`ping` sends ICMP *echo requests* and waits for *echo replies*:

```bash
ping -c 3 peer
```

`-c 3` stops after three requests. Each reply line shows the round-trip time, and the summary shows the packet loss. Ordinary users can ping without `sudo`: Ubuntu's `ping` carries the `cap_net_raw` file capability (see `getcap /usr/bin/ping`), and the kernel also offers unprivileged ICMP sockets to the groups in `net.ipv4.ping_group_range`. `-W` sets how many seconds to wait for a reply.

> [!WARNING]
> A failed ping doesn't prove that a host is down: many firewalls drop ICMP. And a successful ping only proves layers 1 to 3. The web server can still be stopped. Use ping as one clue among several.

## tracepath, traceroute and mtr: the way there

Every IP packet carries a **TTL**, *time to live*, and each router on the way lowers it by one. A router that lowers it to zero drops the packet and sends back an ICMP *time exceeded* message, which reveals the router's address. Tracing tools send probes with TTL 1, 2, 3 and so on, and list who answers at each step:

```bash
tracepath peer
traceroute peer
mtr --report -c 5 peer
```

- `tracepath` needs no privileges and also discovers the path's **MTU**, the largest packet that fits.
- `traceroute` sends three probes per hop, as UDP by default, and prints a `*` for each probe that gets no answer.
- `mtr` combines traceroute and ping: it keeps probing every hop and shows loss and latency per hop. `--report` runs `-c` cycles, prints a table and exits, which is what you paste into a ticket.

All three show **one hop**: the peer itself. Your container and the peer are attached to the same Docker network, one Ethernet segment, so packets go straight to the peer without crossing a router, and no TTL ever expires on the way. Trace an outside address and the first hop is the gateway:

```bash
mtr --report -c 2 -n 203.0.113.5
```

The second hop shows `???` with 100% loss: `203.0.113.0/24` is a documentation range (RFC 5737) that's never routed, and nothing beyond the gateway answers. In a real trace, `???` or `*` in the *middle* of a path is often harmless (that router just doesn't answer probes). Loss that starts at one hop and continues to the end is the interesting kind. `-n` skips reverse DNS lookups, which is faster and shows the real addresses.

> [!NOTE]
> A trace to an unreachable address keeps probing for up to 30 hops. Press Control-C to stop it, or limit it with `tracepath -m 5` or `traceroute -m 5`.

::exercise[path-report]

## nc: is the port open?

A host that answers pings may still have nothing listening on the port you need. `nc` (netcat) checks without speaking any protocol: `-z` only connects and disconnects, and `-v` reports the result. `-w` sets a timeout in seconds:

```bash
nc -zv peer 80
nc -zv -w 3 peer 20-25
```

The first prints `Connection to peer (…) 80 port [tcp/http] succeeded!`, and the second tries every port in the range and reports each one. The exit status is 0 when the connection worked, so nc fits in scripts:

```console verify=output
$ nc -z -w 3 peer 80 2>/dev/null; echo "exit $?"
exit 0
$ nc -z -w 3 peer 8080 2>/dev/null; echo "exit $?"
exit 1
```

nc writes its messages to stderr, which `2>/dev/null` hides here, so only the exit status is left.

::exercise[open-ports]

## Four ways to fail

When a connection fails, the exact error message tells you which layer broke. You can reproduce each one here.

**The name doesn't resolve.** No address was found, so no packet was ever sent:

```console verify=output
$ curl -s -o /dev/null http://nosuchhost.invalid/; echo "exit $?"
exit 6
```

curl's exit status 6 means *Couldn't resolve host*, and nc says `Name or service not known`. `.invalid` is reserved (RFC 6761) and never exists. Check the spelling, `getent hosts` and `/etc/resolv.conf`.

**Connection refused.** The host is up and answered *immediately*: the TCP specification (RFC 9293) says a host sends a **reset** (RST) in reply to a connection attempt on a port where nothing listens. A firewall rule that *rejects* with a reset looks the same.

```console verify=output
$ curl -s -o /dev/null http://peer:8080/; echo "exit $?"
exit 7
```

Exit status 7 is *Failed to connect*, and `nc -zv peer 8080` says `Connection refused`. The network is fine. The problem is on that host: the service isn't running, or it listens on another port or address.

**Connection timed out.** *Nothing* came back. The client resends its connection request a few times and finally gives up. Packets are being dropped silently: a wrong or unused address, a host that's switched off, or a firewall that *drops*. Always set a short timeout when you test this, or you'll wait more than a minute for the kernel's default:

```bash
nc -zv -w 3 203.0.113.5 80
curl --connect-timeout 3 http://203.0.113.5/
```

nc reports `timed out: Operation now in progress` after three seconds, and curl exits with status 28, *Timeout was reached*.

**No route to host.** Your own system, or a router on the way, says the address can't be reached. On your own network segment this happens when nobody answers the ARP question "who has this address?". Try an unused address in your own subnet. If `ip -br addr` shows `172.19.0.3/16`, for example:

```bash
nc -zv -w 5 172.19.0.250 80
```

After about three seconds of unanswered ARP requests, the kernel gives up with `No route to host`. A similar message, `Network is unreachable`, means your routing table has no route for that address at all.

| Message | Meaning | Look at |
|---|---|---|
| `Could not resolve host` / `Name or service not known` | DNS found no address | the name, `/etc/hosts`, `/etc/resolv.conf` |
| `No route to host` / `Network is unreachable` | no way to send the packet | addresses, routes, ARP, the gateway |
| `Connection timed out` | packets disappear without an answer | firewalls, the address, whether the host is up |
| `Connection refused` | the host answered: nothing listens there | the service on that host |

## The application layer: curl -v and timings

When the port is open but the service misbehaves, `curl -v` shows each step: the address it chose (`Trying …`), the TCP connection (`Connected to …`), then the request and response, as in the HTTP lesson. `-w` can time each phase:

```bash
curl -s -o /dev/null -w 'dns %{time_namelookup}s  connect %{time_connect}s  first byte %{time_starttransfer}s  total %{time_total}s\n' http://peer/
```

Each value is counted from the start of the request. A slow `dns` points at the resolver, a slow `connect` at the network path, and a long gap between `connect` and `first byte` at the server itself, which takes long to produce its answer. On this tiny network, everything takes well under a millisecond.

::exercise[diagnose-ticket]

## What you learned

- Troubleshoot in layers: link, IP, route, DNS, reachability, port, application. Each layer has its own tool.
- `ping` tests reachability (but firewalls may drop it), and `tracepath`, `traceroute` and `mtr --report` show the path hop by hop. Here it's one hop, because the peer shares your network segment.
- `nc -zv host port` checks a TCP port without speaking the protocol.
- *Refused* means the host answered with a reset (nothing listening), *timed out* means nothing answered, *no route* means the packet couldn't be sent, and *could not resolve* means DNS failed.
- `curl -v` and `-w '%{time_connect}'`-style timings show where an application request spends its time.
