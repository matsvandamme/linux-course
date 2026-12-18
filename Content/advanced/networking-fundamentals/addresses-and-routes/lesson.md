# Interfaces and routes

In the last lesson addresses were numbers on paper. Now you'll read them off a running system: which network interfaces it has, which addresses they carry, and where the kernel sends a packet for any destination. For this lesson your container sits on a private network with a second container, called **peer**, so there's someone to talk to.

All of it goes through one command, `ip`, from the *iproute2* package. Its subcommands are objects: `ip link` for interfaces, `ip addr` for addresses, `ip route` for the routing table and `ip neigh` for neighbours. Each can be abbreviated (`ip a`, `ip r`, `ip n`), and `show` is the default action.

## Interfaces and their addresses

Start with the brief view. `-br` (`-brief`) prints one line per interface: name, state and addresses.

```bash
ip -br addr
```

You'll see two interfaces that matter:

- **`lo`**, the **loopback** interface. Traffic to `127.0.0.1` or `::1` goes here and never leaves the machine.
- **`eth0@ifNNNN`**, the container's Ethernet interface, with an address like `172.18.0.3/16`. Docker assigns the address when the container starts, so yours may differ, and it can change the next time the lab starts. The `@ifNNNN` suffix says `eth0` is one end of a **veth pair**, a virtual cable: the other end, interface number NNNN, is plugged into a bridge in Docker's own network namespace.

You may also see a list of tunnel devices such as `tunl0`, `gre0` and `sit0`, all `DOWN` and without addresses. The kernel creates one fallback device per tunnelling driver in every network namespace when those drivers are loaded; they're unused here and safe to ignore.

The full view of one interface shows everything the kernel knows about it:

```console verify=output
$ ip addr show lo
1: lo: <LOOPBACK,UP,LOWER_UP> mtu 65536 qdisc noqueue state UNKNOWN group default qlen 1000
    link/loopback 00:00:00:00:00:00 brd 00:00:00:00:00:00
    inet 127.0.0.1/8 scope host lo
       valid_lft forever preferred_lft forever
    inet6 ::1/128 scope host 
       valid_lft forever preferred_lft forever
```

Read it line by line:

- `1:` is the **interface index**, the kernel's number for it. `lo` is always 1.
- `<LOOPBACK,UP,LOWER_UP>` are flags: `UP` means it's switched on, and `LOWER_UP` means the link below it works (on a real card, a cable is plugged in).
- **`mtu 65536`** is the *maximum transmission unit*, the largest packet the interface sends in one piece. Ethernet's usual MTU is 1500 bytes; loopback can afford a much larger one because nothing travels over a wire.
- `link/loopback` (or `link/ether` on `eth0`) is the hardware address, the **MAC address**. On `eth0` it's six bytes like `da:c6:d9:c7:4a:08`, invented by Docker.
- `inet` is an IPv4 address with its prefix, and `brd` its broadcast address. `inet6` is IPv6.
- `scope host` means the address only works inside this machine; `scope global` (on `eth0`) means it's usable from other hosts.

Now look at your own `eth0`, and pick out its IPv4 address and prefix. `-4` limits the output to IPv4:

```bash
ip -4 addr show dev eth0
```

> [!NOTE]
> `eth0` has no `inet6` line. Docker enables IPv6 on a network only when it's created with IPv6 turned on, and the course network isn't, so `eth0` doesn't even get the `fe80::` link-local address every IPv6 interface would otherwise have. Loopback still has `::1`.

::exercise[my-address]

## The routing table

For every packet it sends, the kernel asks: *which interface, and to whom on that link?* The answer comes from the **routing table**:

```bash
ip route
```

You'll see two lines, something like:

```text
default via 172.18.0.1 dev eth0
172.18.0.0/16 dev eth0 proto kernel scope link src 172.18.0.3
```

- The second line is the **connected route**. The kernel added it itself (`proto kernel`) when the address `172.18.0.3/16` was put on `eth0`: every address in `172.18.0.0/16` is on that link (`scope link`) and can be reached directly. `src` is the source address used for those packets.
- The first line is the **default route**: everything that matches no other route goes **`via`** the **default gateway**, here `172.18.0.1`, a router that knows how to get further. In this lab, the gateway is the Docker bridge on the other end of your veth cable, which forwards traffic towards your Mac and, if there is one, the internet.

When several routes match, the kernel picks the one with the **longest prefix**, the most specific. `default` is `0.0.0.0/0`, the shortest prefix possible, so it only wins when nothing else matches. To ask the kernel which route it would use for one destination, use `ip route get`:

```console verify=output
$ ip route get 127.0.0.1
local 127.0.0.1 dev lo src 127.0.0.1 uid 1000 
    cache <local> 
```

That route comes from a second table, `local`, which the kernel keeps for the machine's own addresses (`ip route show table local`). Try `ip route get` with the peer's address, then with `192.0.2.10`: the first goes straight out of `eth0`, the second `via` the gateway.

::exercise[default-gateway]

## Neighbours: from IP address to MAC address

An Ethernet frame is delivered by MAC address, not by IP address. So before your container can send anything to an address on its own link (the peer, or the gateway), it has to find that machine's MAC address. For IPv4 it broadcasts an **ARP** request ("who has 172.18.0.2?") and caches the reply in the **neighbour table**:

```bash
ip neigh
```

Each line shows an IP address, the interface, the MAC address (`lladdr`) and a state. **`REACHABLE`** means recently confirmed; **`STALE`** means still usable but due to be rechecked; **`DELAY`** and **`PROBE`** mean the kernel is checking right now; and **`FAILED`** means nobody answered. The table may well be empty until your container has talked to someone.

## ping, ICMP and TTL

`ping` sends **ICMP echo request** packets and waits for **echo replies**. ICMP is the Internet Control Message Protocol, which carries errors and diagnostics alongside IP. `-c 3` stops after three requests instead of running until Control-C:

```bash
ping -c 3 peer
```

Each reply line shows the peer's address, a sequence number (`icmp_seq`), a **`ttl`** and the round-trip time. The summary counts lost packets, which is often the most useful number.

The **TTL** (time to live) is a counter in every IP packet. The sender sets it, every router that forwards the packet subtracts 1, and a router that brings it to 0 drops the packet and sends back an ICMP *time exceeded* error. That stops a packet from circling forever in a routing loop. Linux starts at 64:

```console verify=output
$ sysctl net.ipv4.ip_default_ttl
net.ipv4.ip_default_ttl = 64
```

The peer's replies arrive with `ttl=64`, untouched, because the peer is on the same link: no router in between. A reply with `ttl=57` from a Linux server would tell you it crossed 7 routers.

`ping` is also a quick yes-or-no test in scripts, because it exits 0 when replies arrive. `-q` keeps it quiet except for the summary:

```console verify=output
$ ping -c 1 -q peer > /dev/null && echo "peer answers"
peer answers
```

Run `ip neigh` again after pinging: the peer is now in the neighbour table.

> [!TIP]
> No reply doesn't always mean the host is down: many firewalls drop ICMP. Use ping as a first test, and test the actual service port (next lessons) before concluding anything.

::exercise[peer-address]

## Reading, not changing

On a real machine, `ip addr add`, `ip link set` and `ip route add` change the configuration on the fly (and the next reboot forgets it). Changing the network takes the `CAP_NET_ADMIN` capability, which this lab's container doesn't have, even for root:

```console verify=output exit=2
$ sudo ip addr add 192.0.2.1/24 dev lo
RTNETLINK answers: Operation not permitted
```

> [!LIMITATION]
> This lab can't change interfaces or routes. Reading them is the skill you need first, and it's the same on any Linux system. You'll add addresses, routes and whole virtual networks in the Expert module *Advanced networking*, whose lab has `CAP_NET_ADMIN`.

## What you learned

- `ip -br addr` and `ip addr show` list interfaces with their state, MTU, MAC address and addresses; `lo` is loopback, and `eth0` here is one end of a Docker veth pair.
- `ip route` shows the connected route for your own network and the default route via the gateway; the longest matching prefix wins, and `ip route get` shows the decision.
- `ip neigh` is the ARP cache that maps neighbours' IP addresses to MAC addresses.
- `ping` uses ICMP echo; the TTL drops by one at every router, starting from 64 on Linux.
