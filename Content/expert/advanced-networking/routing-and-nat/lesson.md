# Routing and NAT

Two namespaces on the same network just talk. The interesting problems start when they're on *different* networks, or when one of them has to reach the outside world: that takes a **router**, and often **NAT**. Your lab container already is one, in the way every Docker host is: it connects a private network to another. In this lesson you'll turn the container, and then a namespace, into a router, and watch what the kernel does with a packet that isn't for it.

## One routing table per namespace

Each namespace has its own routing table, so a namespace only knows the networks it's directly connected to until you tell it more. Here's a small network with three namespaces in a line: `l` (left), `r` (the router in the middle) and `s` (right). Left and router share `10.97.1.0/24`, router and right share `10.97.2.0/24`, and the router has an address on both. The `ip link add A netns X type veth peer name B netns Y` form creates both ends in place:

```console verify=output
$ sudo ip netns add an-demo-l
$ sudo ip netns add an-demo-r
$ sudo ip netns add an-demo-s
$ sudo ip link add an-dl netns an-demo-l type veth peer name an-drl netns an-demo-r
$ sudo ip link add an-ds netns an-demo-s type veth peer name an-drs netns an-demo-r
$ sudo ip -n an-demo-l addr add 10.97.1.2/24 dev an-dl
$ sudo ip -n an-demo-r addr add 10.97.1.1/24 dev an-drl
$ sudo ip -n an-demo-r addr add 10.97.2.1/24 dev an-drs
$ sudo ip -n an-demo-s addr add 10.97.2.2/24 dev an-ds
$ for p in an-demo-l:an-dl an-demo-r:an-drl an-demo-r:an-drs an-demo-s:an-ds; do sudo ip -n ${p%%:*} link set ${p##*:} up; done
$ sudo ip netns exec an-demo-l ping -c1 -W1 10.97.2.2; echo "exit status $?"
ping: connect: Network is unreachable
exit status 2
```

`Network is unreachable` is the kernel saying that the routing table has no entry for `10.97.2.2`. The left namespace knows only its connected route, `10.97.1.0/24`. Give it a route: *to reach anything else, send the packet to the router.* The simplest form is a **default route**, which matches every destination that no more specific route covers:

```bash
sudo ip -n an-demo-l route add default via 10.97.1.1
```

`via` names the **gateway**: the next router on the way. It must be an address on a network the namespace is already connected to, so that the kernel can find the gateway's MAC address with ARP and put the packet on the wire to it.

## What a router does

A host that receives a packet addressed to someone else normally drops it. A **router** is a host that is willing to pass it on instead: it looks up the packet's destination in its own routing table, decreases the TTL by one, and sends it out of the right interface. Linux does that only when **forwarding** is switched on, with the sysctl `net.ipv4.ip_forward` (0 means off, 1 means on). Like everything under `/proc/sys/net`, it belongs to one network namespace.

Look at the failure first. The packet below reaches the router `an-demo-r`, but forwarding there is off:

```console verify=output
$ sudo ip -n an-demo-l route add default via 10.97.1.1
$ sudo ip netns exec an-demo-r sysctl -w net.ipv4.ip_forward=0
sysctl: setting key "net.ipv4.ip_forward", ignoring: Read-only file system
net.ipv4.ip_forward = 0
```

> [!LIMITATION]
> Docker mounts `/proc/sys` read-only inside containers, so `sysctl -w` can't change anything, even as root with `CAP_NET_ADMIN`. Worse, it prints `ignoring` and **exits with status 0**, and it still echoes the new value. Never trust a `sysctl -w` here: read the value back from `/proc/sys`.
>
> There's a clean way round it. `ip netns exec` runs its command in a **private mount namespace**, so you can remount `/proc/sys` read-write in there, change the sysctl, and the remount disappears with the command. The sysctl itself isn't a mount property: it's a setting of the network namespace, and it stays.
>
> The first thing you'll see on a normal Linux host is a new namespace with forwarding **off** (`ip_forward = 0`). Here it starts **on**: a new namespace copies the setting of the initial namespace of the Docker VM, where Docker has switched it on (kernel documentation: `devconf_inherit_init_net`). That's why the examples switch it *off* first.

```console verify=output
$ sudo ip netns exec an-demo-r sh -c 'mount -o remount,rw /proc/sys && sysctl -w net.ipv4.ip_forward=0'
net.ipv4.ip_forward = 0
$ sudo ip netns exec an-demo-r cat /proc/sys/net/ipv4/ip_forward
0
$ sudo ip netns exec an-demo-l ping -c1 -W1 10.97.2.2 | grep -o '100% packet loss'
100% packet loss
```

The packet arrived at the router and the router dropped it. Now switch forwarding on, in the same way:

```console verify=output
$ sudo ip netns exec an-demo-r sh -c 'mount -o remount,rw /proc/sys && sysctl -w net.ipv4.ip_forward=1'
net.ipv4.ip_forward = 1
$ sudo ip netns exec an-demo-l ping -c1 -W1 10.97.2.2 | grep -o '100% packet loss'
100% packet loss
```

Still nothing, and this time the router does its job. The echo request reaches `10.97.2.2`, which tries to reply to `10.97.1.2`. The right namespace has no route to that network, so the reply has nowhere to go. That's the **return path problem**: routing is needed in both directions. Give the right namespace the same kind of route:

```console verify=output
$ sudo ip -n an-demo-s route add default via 10.97.2.1
$ sudo ip netns exec an-demo-l ping -c1 -W2 10.97.2.2 | grep -o 'ttl=[0-9]*'
ttl=63
$ sudo ip -n an-demo-l route get 10.97.2.2 | awk 'NR == 1 {print $1, $2, $3, $4, $5}'
10.97.2.2 via 10.97.1.1 dev an-dl
```

`ttl=63`: the packet started with TTL 64, and the router subtracted one. A reply with TTL 64 would mean the machine is on the same network, and the TTL a reply arrives with tells you how many routers sat in between. `ip route get ADDRESS` asks the kernel which route it would use, without sending anything. Time to tidy up:

```console verify=output
$ for n in l r s; do sudo ip netns del an-demo-$n; done
```

::exercise[route-between]

## Reaching the outside: NAT

The namespaces use **private addresses** (`10.0.0.0/8`, `172.16.0.0/12` and `192.168.0.0/16`). Nobody outside your network knows a route back to them. If a namespace `10.96.0.2` sends a request to the peer through the container, the packet arrives at the peer with the source address `10.96.0.2`. The peer then sends its reply to its default gateway, Docker's bridge, which knows nothing about `10.96.0.0/24`, and the reply is lost.

**NAT** (network address translation) solves this by rewriting addresses on the router. **Source NAT** replaces the *source* address of an outgoing packet with the router's own, remembers the conversation, and translates the reply back on its way in. **Masquerading** is source NAT that automatically uses the address of the outgoing interface, so it needs no configuration when that address changes (like `eth0` here, whose address Docker chooses). This is how your home router lets every device share one public address, and it's what Docker does for every container that reaches the internet.

`getent hosts peer` asks the system's resolver for a name and prints the address, which the next commands keep in the shell variable `PEER`. `curl -s -m 3` fetches a page silently and gives up after 3 seconds.

First the plumbing: a namespace behind a veth pair, with the container's end as its gateway (and `lo` up, as you learned in the first lesson). The container's own `ip_forward` is already on, because it is the VM's setting:

```console verify=output
$ sudo ip netns add an-demo-n
$ sudo ip link add an-dtr type veth peer name an-dtn netns an-demo-n
$ sudo ip addr add 10.96.0.1/24 dev an-dtr
$ sudo ip link set an-dtr up
$ sudo ip -n an-demo-n addr add 10.96.0.2/24 dev an-dtn
$ sudo ip -n an-demo-n link set an-dtn up
$ sudo ip -n an-demo-n link set lo up
$ sudo ip -n an-demo-n route add default via 10.96.0.1
$ sysctl net.ipv4.ip_forward
net.ipv4.ip_forward = 1
$ PEER=$(getent hosts peer | awk '{print $1}'); sudo ip netns exec an-demo-n curl -s -m 3 http://$PEER/status; echo "exit status $?"
exit status 28
```

The namespace routes towards the container, the container forwards the packet out of `eth0` to the peer, but the reply never finds its way back (curl exit status 28 means a timeout). Now add the NAT rule. NAT has its own kind of chain in nftables: a chain of `type nat` on the `postrouting` hook, the point where a packet leaves the machine after the routing decision. Use a table of your own: **never** `nft flush ruleset`, which would delete Docker's own `ip nat` table too, and with it the container's name resolution.

```console verify=output
$ sudo nft add table ip an-demo-nat
$ sudo nft add chain ip an-demo-nat postrouting '{ type nat hook postrouting priority srcnat; policy accept; }'
$ sudo nft add rule ip an-demo-nat postrouting ip saddr 10.96.0.0/24 oifname "eth0" masquerade
$ PEER=$(getent hosts peer | awk '{print $1}'); sudo ip netns exec an-demo-n curl -s -m 5 http://$PEER/status
peer is up
$ sudo nft list table ip an-demo-nat
table ip an-demo-nat {
	chain postrouting {
		type nat hook postrouting priority srcnat; policy accept;
		ip saddr 10.96.0.0/24 oifname "eth0" masquerade
	}
}
```

Read the rule left to right: `ip saddr 10.96.0.0/24` matches packets whose source is in the namespace's network, `oifname "eth0"` those leaving through `eth0`, and `masquerade` rewrites their source address. Limiting the rule to that source and interface matters: a NAT rule that matches everything also rewrites the container's own traffic. `priority srcnat` is a named priority (100) that places the chain at the usual spot among the hooks' chains.

The kernel remembers every translation in its **connection tracking** table, **conntrack**. A nat chain only sees the **first packet** of a connection; the kernel applies the same translation to every later packet of the connection, and reverses it on the reply, by looking it up in conntrack. The `conntrack` tool isn't installed here, but the table is a file that root can read, with the original direction and the reply direction of every flow. The reply's destination is the container's `eth0` address, because that's the source the peer saw:

```console verify=output
$ PEER=$(getent hosts peer | awk '{print $1}'); ME=$(ip -4 -o addr show dev eth0 | awk '{print $4}' | cut -d/ -f1); sudo grep 'src=10.96.0.2' /proc/net/nf_conntrack | grep -q "src=$PEER dst=$ME" && echo "the peer was told eth0's address"
the peer was told eth0's address
```

> [!NOTE]
> Masquerade is one kind of **source NAT**. Its counterpart is **destination NAT**: a rule `dnat to 10.96.0.2:8080` in a nat chain on the `prerouting` hook sends connections that arrive at the container to a namespace behind it. That is how `docker run -p 8080:80` publishes a port. Write both with the same table and chain types, only the hook and the statement change.

::exercise[masquerade-out]

## Names inside a namespace

The namespace reaches the peer by *address*. By *name* it doesn't:

```console verify=output
$ sudo ip netns exec an-demo-n curl -s -m 5 http://peer/status; echo "exit status $?"
exit status 6
```

(Exit status 6 is curl's "couldn't resolve host".) The namespace's `/etc/resolv.conf` is the container's file, which points to `127.0.0.11`: Docker's built-in DNS resolver. That address is on the container's loopback, and the namespace has a loopback of its own, with nothing listening on it. Remember what `ip netns exec` does with files of `/etc/netns/NAME/`: it lays them over the `/etc` files of the same name, for that command only. A private `resolv.conf` pointing at a resolver the namespace *can* reach solves it. The peer runs DNS for the zone `course.test`:

```console verify=output
$ PEER=$(getent hosts peer | awk '{print $1}')
$ sudo mkdir -p /etc/netns/an-demo-n
$ echo "nameserver $PEER" | sudo tee /etc/netns/an-demo-n/resolv.conf > /dev/null
$ sudo ip netns exec an-demo-n curl -s -m 5 http://www.course.test/status
peer is up
```

Docker's resolver only knows container names, and it's not reachable from here, so `peer` itself still wouldn't resolve in the namespace, but `www.course.test` and `peer.course.test` do. Clean up the demo:

```console verify=output
$ sudo rm -r /etc/netns/an-demo-n
$ sudo nft delete table ip an-demo-nat
$ sudo ip link del an-dtr
$ sudo ip netns del an-demo-n
```

::exercise[dns-in-namespace]

## How it fits together

You just built what Docker builds for a container: a namespace (the container), a veth pair into a bridge, a default route via the bridge's address, forwarding switched on in the host's namespace, and a masquerade rule for the container network in the host's `postrouting` chain. (Docker's table `ip nat` inside your lab container only holds the redirect for its DNS resolver; the masquerade rule for the whole network lives on the Docker host side, one level out.)

When something doesn't work, test one hop at a time: ping the gateway, ping the next network, check the return route, then look at forwarding and at the NAT rule. A `counter` statement in a rule (`... masquerade` becomes `... counter masquerade`) shows how many packets matched it in `nft list table`.

## What you learned

- Every network namespace has its own routing table. Reaching another network needs a route (a `default` route `via` a gateway on a connected network), and **the return path** needs one too.
- A router is a host with `net.ipv4.ip_forward=1`; each router it crosses lowers the TTL by one. The sysctl belongs to one namespace. In this lab, `/proc/sys` is read-only, so change it with `ip netns exec NS sh -c 'mount -o remount,rw /proc/sys && sysctl -w …'` and read it back from `/proc/sys`.
- Masquerading is source NAT with the outgoing interface's address: a table of your own with a chain `type nat hook postrouting` and a rule such as `ip saddr NET oifname "eth0" masquerade`. Never flush Docker's table.
- Conntrack remembers each translation; only the first packet of a connection meets the nat chain. `/proc/net/nf_conntrack` shows the entries.
- A namespace has its own `/etc/resolv.conf` through `/etc/netns/NAME/resolv.conf`.
