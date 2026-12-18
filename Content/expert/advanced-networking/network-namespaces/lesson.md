# Network namespaces and veth pairs

Every container you start with Docker has its own network: its own `eth0`, its own IP address, its own routing table and its own ports. There's no magic in that. The kernel can give each group of processes a separate copy of the whole network stack, called a **network namespace**, and a **veth pair** acts as a virtual cable between two of them. In this lesson you'll build those pieces by hand, the same ones Docker builds every time a container starts. Everything that follows in this module stands on them.

Your lab container has the `NET_ADMIN` and `SYS_ADMIN` capabilities. Creating links and addresses takes the first, and `ip netns add` needs the second, because it mounts a file. Every command below runs with `sudo`.

## What a network namespace holds

Each network namespace has its own:

- network **interfaces** (devices),
- **IPv4 and IPv6 stacks**, with their addresses, **routing tables** and neighbour (ARP) tables,
- **firewall rules** (netfilter, so `nft` rules too),
- **sockets** and port numbers: two namespaces can both listen on port 80 without a clash,
- `/proc/net` and `/sys/class/net`, and the sysctls under `/proc/sys/net`.

A process belongs to exactly one network namespace at a time, and sees only that one. Your terminal runs in the container's namespace, which is the one with `eth0`. The kernel frees a namespace when its last process exits, unless something else keeps it alive. That's what `ip netns` does: it holds a namespace open by bind-mounting it onto a file in `/run/netns`, so a namespace can exist with no process in it at all.

## Creating a namespace

```console verify=output
$ sudo ip netns add an-demo
$ ip netns list | grep an-demo
an-demo
$ [ "$(readlink /proc/self/ns/net)" != "$(sudo ip netns exec an-demo readlink /proc/self/ns/net)" ] && echo "different network namespaces"
different network namespaces
```

`/proc/self/ns/net` is a link that identifies a process's network namespace. The two `readlink` calls disagree, because `ip netns exec NAME command` starts `command` inside namespace `NAME`. It also gives that command a private mount namespace in which `/sys` is remounted, so `/sys/class/net` shows the namespace's devices and not the container's, and in which files from `/etc/netns/NAME/` are bind-mounted over their `/etc` counterparts (you'll use that for DNS in a later lesson).

A brand-new namespace is almost empty. It has a loopback interface, and that is **down**. It has no addresses, no routes and no sockets:

```console verify=output
$ sudo ip netns exec an-demo ip -br link show lo
lo               DOWN           00:00:00:00:00:00 <LOOPBACK> 
$ sudo ip netns exec an-demo ip route
$ sudo ip netns exec an-demo ping -c1 127.0.0.1; echo "exit status $?"
ping: connect: Network is unreachable
exit status 2
```

`-br` is the brief output format, `ip route` printing nothing means an empty routing table, and `ping -c1` sends a single echo request and stops. Even `127.0.0.1` is unreachable: with `lo` down, the kernel has no route for it.

> [!NOTE]
> Other namespaces show a few extra tunnel devices (`tunl0`, `gre0`, `sit0` and friends). The kernel creates one per loaded tunnelling driver in every new namespace. They're unused and down, so ignore them.

`lo` is switched on like any other interface, and then `127.0.0.1` appears on it. `ip -n NAME …` is shorthand for `ip netns exec NAME ip …`:

```console verify=output
$ sudo ip netns exec an-demo ip link set lo up
$ sudo ip netns exec an-demo ping -c1 -W1 127.0.0.1 | grep -o '1 received'
1 received
$ sudo ip -n an-demo -br -4 addr show lo
lo               UNKNOWN        127.0.0.1/8 
$ sudo ip netns del an-demo
```

(`-W1` makes ping wait at most one second for the reply; `grep -o` prints only the part of the line that matches.) `UNKNOWN` is the normal state for a loopback interface: there's no cable whose state could be known. `ip netns del` removes the name. Once the last process in the namespace exits too, the kernel destroys it.

> [!WARNING]
> `ip -n` and `ip netns exec` need root. Without `sudo` you get `setting the network namespace "…" failed: Operation not permitted`.

::exercise[loopback-up]

### Other ways to get a namespace

`ip netns` is the friendly interface. Underneath is the `unshare(2)` system call, which the `unshare` command wraps. `unshare --net command` runs a command in a brand-new namespace that dies with it. With a file name, `unshare --net=FILE` bind-mounts the new namespace onto `FILE` to keep it, which is exactly what `ip netns add` does with `/run/netns/NAME`:

```console verify=output
$ sudo unshare --net sh -c 'ip link set lo up; ip -br -4 addr show lo'
lo               UNKNOWN        127.0.0.1/8 
$ sudo touch /run/netns/an-demo-u
$ sudo unshare --net=/run/netns/an-demo-u true
$ ip netns list | grep an-demo-u
an-demo-u
$ sudo ip netns del an-demo-u
```

The first command's namespace vanished when `sh` exited. The second one outlived `true` because it was bind-mounted, so `ip netns` could list it. Docker itself keeps each container's namespace alive with a process (the container's PID 1) instead.

## A virtual cable: the veth pair

An empty namespace can't talk to anything. To connect two namespaces you need a link between them, and the kernel provides a **veth pair** (virtual Ethernet): two interfaces created together, where every frame sent into one comes out of the other, like the two ends of a patch cable. The pair is created in your namespace, then one end is moved to another namespace.

```console verify=output
$ sudo ip netns add an-demo-a
$ sudo ip netns add an-demo-b
$ sudo ip link add an-dva type veth peer name an-dvb
$ sudo ip link set an-dva netns an-demo-a
$ sudo ip link set an-dvb netns an-demo-b
$ sudo ip -n an-demo-a addr add 10.99.0.1/24 dev an-dva
$ sudo ip -n an-demo-b addr add 10.99.0.2/24 dev an-dvb
$ sudo ip -n an-demo-a link set an-dva up
$ sudo ip -n an-demo-b link set an-dvb up
$ sudo ip netns exec an-demo-a ping -c1 -W2 10.99.0.2 | grep -o '1 received'
1 received
$ sudo ip -n an-demo-a route
10.99.0.0/24 dev an-dva proto kernel scope link src 10.99.0.1 
$ sudo ip netns exec an-demo-a ls /sys/class/net | grep an-
an-dva
$ sudo ip netns del an-demo-a
$ sudo ip netns del an-demo-b
```

Step by step:

1. `ip link add an-dva type veth peer name an-dvb` creates both ends at once. `type veth` selects the device kind, and `peer name` names the other end. Link names can be at most 15 characters.
2. `ip link set an-dva netns an-demo-a` moves one end into a namespace. The interface vanishes from yours: a device belongs to exactly one namespace. A shortcut creates the pair directly in place: `ip link add A netns NS1 type veth peer name B netns NS2`.
3. Each end gets an IPv4 address with `ip addr add ADDRESS/PREFIX dev NAME`. `/24` means the first 24 bits are the network part, so both ends are on the same network `10.99.0.0/24`.
4. `ip link set NAME up` switches the interface on. New interfaces start **down**, and a veth pair reports its link as down until **both** ends are up. Forgetting `up` is the most common mistake: the ping then says `Destination Host Unreachable`.
5. The kernel itself adds the **connected route** (`proto kernel`) as soon as an address is on an up interface. That's why no `ip route add` was needed: both addresses are on the same network.

The `ls /sys/class/net | grep an-` shows only `an-dva`. `/sys/class/net` is part of the namespace's view too, so the container's own `eth0` isn't listed there (run the `ls` without the `grep` to see what's in there). That's the isolation `network_namespaces(7)` describes.

When either end is deleted, the other vanishes with it. That's also what happens when the namespace holding one end is destroyed:

```console verify=output exit=1
$ sudo ip link add an-dvx type veth peer name an-dvy
$ ip -br link show an-dvy | awk '{print $1, $2}'
an-dvy@an-dvx DOWN
$ sudo ip link del an-dvx
$ ip link show an-dvy
Device "an-dvy" does not exist.
```

The `@an-dvx` after the name says which interface is the peer. In the container's own `eth0@if12`, the peer is in another namespace, so only its index shows: the other end of your `eth0` is a veth end in the Docker VM, plugged into Docker's bridge. The next lesson shows how that bridge works.

::exercise[connect-two]

## Programs inside a namespace

Anything can run in a namespace: `ip netns exec NAME COMMAND` is all it takes. Its sockets live in that namespace only, so the same port can be reused elsewhere, and the rest of the container can't see them. In the exercise below the program is Python's built-in web server:

```bash
sudo ip netns exec NAME python3 -m http.server 8080 --directory ~/some/folder
```

`http.server` serves the files of a directory over HTTP on the given port. `--directory` picks the folder. It stays in the foreground, so end the line with `&` to put it in the background of your terminal, or open a second terminal. Then use `curl` from another namespace to fetch a page from it (`sudo ip netns exec OTHER curl http://ADDRESS:8080/`).

You can ask which processes are in a namespace with `sudo ip netns pids NAME`, and which namespace a process lives in with `ip netns identify PID`. Those are useful when a namespace refuses to disappear because a program is still running in it.

::exercise[serve-in-namespace]

## What you learned

- A network namespace is a separate network stack: own interfaces, routes, firewall rules and sockets. `ip netns add` keeps one alive as a file in `/run/netns`, `ip netns exec NAME cmd` and `ip -n NAME …` work inside it, and `ip netns del` removes the name.
- A new namespace has only a **down** loopback interface; bring it up with `ip link set lo up`.
- A **veth pair** is a virtual cable: create both ends with `ip link add A type veth peer name B`, move one end with `ip link set B netns NS`, then address and **up** both ends. The kernel adds the connected route.
- Deleting one end of a veth pair, or destroying its namespace, removes both ends. Docker's `eth0` is one end of such a pair.
