# Bridges

A veth pair joins exactly two things. To put three namespaces on one network you'd need three cables, and ten would need forty-five. Real networks solve this with a **switch**: every machine plugs one cable into it, and the switch passes Ethernet frames between them. Linux has a switch built into the kernel, the **bridge**. It's what Docker uses to connect your containers: when you started the lab, Docker plugged the container's `eth0` into one.

## A bridge is a virtual switch

A bridge is an interface that has other interfaces, its **ports**, plugged into it. A frame that arrives on one port is forwarded out of the right other port. It works at layer 2: it knows MAC addresses, and it doesn't care about IP.

You create it like any link, with `type bridge`. A port is attached by making the bridge its **master**:

```bash
sudo ip link add an-demo-br type bridge
sudo ip link set an-demo-br up
sudo ip link set SOME-INTERFACE master an-demo-br
```

Only the container-side end of each veth pair is plugged into the bridge. The other end moves into a namespace and carries the address, like a computer's network card. Here's a complete small network: one bridge and three "computers". The `for` loop does the same six steps for each of the three:

```console verify=output
$ sudo ip link add an-dbr type bridge
$ sudo ip link set an-dbr up
$ for n in 1 2 3; do sudo ip netns add an-demo-$n; sudo ip link add an-dp$n type veth peer name an-dq$n; sudo ip link set an-dq$n netns an-demo-$n; sudo ip link set an-dp$n master an-dbr up; sudo ip -n an-demo-$n addr add 10.98.0.$n/24 dev an-dq$n; sudo ip -n an-demo-$n link set an-dq$n up; done
$ sudo ip netns exec an-demo-1 ping -c1 -W2 10.98.0.3 | grep -o '1 received'
1 received
```

The loop's steps, once more: make a namespace, make a veth pair, move one end into the namespace, plug the other end into the bridge and switch it on (`master an-dbr up` can be one command), address the namespace end, switch it on. The bridge needs no IP address for any of this to work: a switch doesn't have one.

> [!NOTE]
> Plugging in and switching on are separate: a port that is `down` carries nothing, and so does a bridge that is `down`. If the pings fail, check `ip -br link` for `DOWN`.

::exercise[three-on-a-bridge]

## Looking at the bridge

`bridge` is the iproute2 tool for bridge details. `bridge link show` lists the ports of all bridges with their state, and `ip link show master NAME` lists the ports of one bridge. The ports of `an-dbr` are the lines that say `master an-dbr`:

```console verify=output
$ bridge link show | grep 'master an-dbr ' | grep -o 'state [a-z]*'
state forwarding
state forwarding
state forwarding
$ ip -br link show master an-dbr | wc -l
3
```

`forwarding` means a port passes frames. With **STP** (Spanning Tree Protocol) switched on, a port would first spend time in `listening` and `learning` states while the bridges work out how to avoid loops. A Linux bridge starts with STP **off**, as you can see in its details (`-d` for details):

```console verify=output
$ ip -d link show an-dbr | grep -o 'stp_state [0-9]'
stp_state 0
```

> [!WARNING]
> With STP off, a loop (two bridges joined by two cables, say) makes broadcast frames circle forever and the network collapses. Don't build a loop. `ip link set an-dbr type bridge stp_state 1` switches STP on for a bridge that needs to tolerate one.

### The forwarding database

How does the bridge know which port leads to which MAC address? It **learns**. Every frame it receives carries the sender's MAC address, so the bridge remembers "this MAC lives behind this port". The table is the **forwarding database** (FDB), and `bridge fdb show br NAME` prints it. Entries that were learned from traffic are `dynamic`, and the kernel forgets one after the bridge's **ageing time** without traffic from that MAC: 300 seconds by default (`ageing_time 30000` in the `ip -d` output, in hundredths of a second). Entries of the ports' own addresses are `permanent`. A line looks like this:

```text
a2:07:cc:80:96:f4 dev an-dp1 master an-dbr
```

It says that the MAC address `a2:07:cc:80:96:f4` was learned on the port `an-dp1` of the bridge `an-dbr`. A frame for an address the bridge hasn't learned yet is **flooded** out of every port, and the owner's reply teaches the bridge where it is. The pings above taught it:

```console verify=output
$ [ "$(bridge fdb show br an-dbr | grep -vc permanent)" -ge 2 ] && echo "MAC addresses learned"
MAC addresses learned
```

(`grep -vc permanent` counts the lines that are *not* permanent, so the learned ones.) To trace a namespace's interface to its bridge port, take the interface's MAC address (`sudo ip -n NAMESPACE link show`) and find it in the table. If the address isn't in there, the bridge hasn't seen traffic from it for a while: send a ping from that namespace and look again.

::exercise[which-port]

## Giving the bridge an address

A bridge isn't only a switch. It also **is an interface** of the container, the way a switch with a management port is also a host on its network. The three namespaces can talk to each other, but the container can't reach them: it has no address on their network, so its packets for `10.98.0.1` go out through the default route, towards Docker's gateway. Put an address on the bridge, and the container joins the network:

```console verify=output
$ ping -c1 -W1 10.98.0.1 > /dev/null; echo "exit status $?"
exit status 1
$ sudo ip addr add 10.98.0.254/24 dev an-dbr
$ ping -c1 -W2 10.98.0.1 | grep -o '1 received'
1 received
$ ip route | grep an-dbr
10.98.0.0/24 dev an-dbr proto kernel scope link src 10.98.0.254 
```

The kernel added the connected route for `10.98.0.0/24` as soon as the bridge got its address. The same address is also the way *out* for the namespaces: if you give them `10.98.0.254` as their gateway, the container can route their traffic, the subject of the next lesson. That's how the `172.18.0.1` gateway of your own `eth0` works: it's the address on Docker's bridge.

Time to tidy up the demo network. Deleting the bridge doesn't delete its veth ends, but deleting the namespaces destroys the ends inside them, and with those their partners:

```console verify=output
$ sudo ip link del an-dbr
$ for n in 1 2 3; do sudo ip netns del an-demo-$n; done
```

::exercise[host-address]

## This is what Docker does

Docker's default network is a bridge called `docker0` in the Docker host's namespace. The networks you create yourself (`docker network create`, which is what your lab's private network with the peer is) get a bridge each, named `br-` and a part of the network's ID. When a container starts, Docker:

1. creates a namespace for it,
2. creates a veth pair, plugs one end into the bridge and moves the other into the container as `eth0`,
3. gives that `eth0` an address from the network's subnet and a default route via the bridge's own address (the `172.18.0.1` you saw), and
4. adds NAT rules on the host so the container can reach the outside. You'll write such a rule in the next lesson.

The `@ifNN` after your own `eth0` is the index of the other end of the veth pair in the Docker VM, a port of that bridge. The peer's `eth0` is plugged into the very same bridge, which is why your container and `peer` can ping each other directly, as two of your namespaces can here.

## What you learned

- A Linux bridge is a virtual switch: `ip link add NAME type bridge`, `ip link set PORT master NAME`, and bring bridge and ports up. Only the container-side end of each veth pair joins the bridge.
- `bridge link show` lists the ports with their state (`ip link show master NAME` lists one bridge's ports); STP is off by default, so never build a loop.
- The bridge **learns** MAC addresses from traffic and keeps them in the forwarding database (`bridge fdb show br NAME`) for 300 seconds by default; frames for unknown addresses are flooded.
- The bridge is also an interface: give it an address and the container itself joins the network. That's how Docker's bridges, and the gateway address on them, work.
