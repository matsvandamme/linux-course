# Traffic control

So far the virtual networks you built were perfect: no delay, no loss, as much speed as the CPU allows. Real networks aren't. A link across an ocean has a latency of a hundred milliseconds, a bad wireless connection drops packets, and a cheap uplink has a fixed bandwidth. Linux has a subsystem to control all of that, **traffic control**, and its tool is `tc`. You use it to protect important traffic and to limit bandwidth, and, as in this lesson, to **make a good network behave like a bad one** so you can test how software copes with it.

## Queues and qdiscs

Whenever the kernel sends a packet out of an interface, the packet goes through that interface's **queueing discipline**, or **qdisc**. A qdisc decides when, and in which order, packets leave, and whether some are dropped. The simplest qdisc is a FIFO queue. Every interface has a qdisc, and `tc qdisc show` lists them:

```console verify=output
$ tc qdisc show dev eth0 | awk '{print $1, $2}'
qdisc noqueue
```

`noqueue` means no queue at all: virtual interfaces like veth ends and Docker's `eth0` hand their packets straight on. You replace a qdisc by attaching a new one to the interface's **root**, and the packets of the interface go through it from then on. Removing it, with `tc qdisc del dev NAME root`, brings back the default.

Three kinds of objects make up traffic control:

- A **qdisc** queues packets. *Classless* qdiscs (`netem`, `tbf`, `sfq`, `pfifo`) treat all packets alike.
- *Classful* qdiscs (`htb`, `prio`, `hfsc`) contain **classes**, each with its own rate or priority, forming a tree.
- **Filters** (`tc filter`) decide which class a packet goes into, by matching on addresses, ports and other header fields.

> [!LIMITATION]
> Ubuntu's default qdisc, `fq_codel`, isn't built into the lab's Linux kernel, nor are `codel`, `fq`, `red` and `cake`. `netem`, `tbf`, `htb`, `prio`, `sfq`, `hfsc` and the FIFOs are. Virtual interfaces show `noqueue` here anyway. The lesson sticks to what exists, and that's enough to learn how it all fits together.

An interface's qdisc is about the packets it *sends*. This is the most important thing to remember about `tc`: a qdisc shapes **egress**, the traffic leaving the interface. It can't hold back what arrives (the special `ingress` qdisc can only police it).

## Measure first

A test of a delay needs a number to compare with. `ping -c COUNT -q` prints only the summary, and its last line has the round-trip time (rtt) as `min/avg/max/mdev`:

```text
rtt min/avg/max/mdev = 0.038/0.046/0.054/0.008 ms
```

The times vary from run to run, which is why the examples below turn them into a yes or no with `awk`. Using `/` as the separator, the average is the fifth field. For a download, `curl` prints its own measurements with `-w` (write-out): `curl -s -o /dev/null -w '%{time_total}\n' URL` gives the total time in seconds and `%{speed_download}` the average speed in bytes per second.

You need a cable to measure on. This is the pair of namespaces from the first lesson; `tc` doesn't care which namespace it works in, and `ip netns exec NAME tc …` runs it in one:

```console verify=output
$ sudo ip netns add an-demo-a
$ sudo ip netns add an-demo-b
$ sudo ip link add an-dta netns an-demo-a type veth peer name an-dtb netns an-demo-b
$ sudo ip -n an-demo-a addr add 10.95.0.1/24 dev an-dta
$ sudo ip -n an-demo-b addr add 10.95.0.2/24 dev an-dtb
$ sudo ip -n an-demo-a link set an-dta up
$ sudo ip -n an-demo-b link set an-dtb up
$ sudo ip netns exec an-demo-a ping -c3 -q -W3 10.95.0.2 | awk -F/ '/^rtt/ {print ($5 < 5) ? "fast" : "slow"}'
fast
```

## netem: delay

**netem** (network emulator) is the qdisc that makes a link behave badly. Its first trick is delay: every packet is held back for the given time before it leaves the interface.

```console verify=output
$ sudo ip netns exec an-demo-a tc qdisc add dev an-dta root handle 1: netem delay 100ms 10ms
$ sudo ip netns exec an-demo-a tc qdisc show dev an-dta | cut -d' ' -f1-4,7- | tr -s ' '
qdisc netem 1: root limit 1000 delay 100ms 10ms
$ sudo ip netns exec an-demo-a ping -c4 -i 0.2 -q -W3 10.95.0.2 | awk -F/ '/^rtt/ {print ($5 > 85 && $5 < 130) ? "about 100 ms" : "unexpected"}'
about 100 ms
```

Take the command apart:

- `tc qdisc add dev an-dta root …` attaches a qdisc to the interface's root. `handle 1:` names it (the handle is a hexadecimal number and a colon); without one the kernel invents one, which then differs on every run. (`cut` drops two columns of the output that aren't stable.)
- `delay 100ms 10ms` is the base delay and an optional **jitter**: each packet is delayed by 100 ms plus or minus up to 10 ms. A third value, a percentage, adds correlation between consecutive delays. `distribution normal` shapes the variation.
- `limit 1000` in the output is the number of packets netem will hold at once.

The delay is applied to packets *leaving `an-dta`*. A ping's request leaves `an-dta`, and the reply leaves `an-dtb`, where nothing is configured, so the round trip takes about 100 ms, not 200. Put 100 ms on both ends and the round trip doubles. The same holds on a real network: you set a delay for one direction.

To change a qdisc that's already there, use `tc qdisc change` (or `replace`, which also adds one if there's none). They can only modify a qdisc of the *same kind*; going from `netem` to `tbf` takes `tc qdisc del dev NAME root` first. Check the result with the totals the kernel keeps: `tc -s qdisc show dev NAME` adds `Sent … bytes … pkt (dropped …, overlimits …)` lines, which grow while traffic flows.

::exercise[add-delay]

## netem: loss and other damage

netem can also drop, duplicate, corrupt or reorder packets. The percentages are chances for each packet:

| Option | Effect |
|---|---|
| `loss 10%` | drops each packet with a 10% chance (an optional second value correlates losses, so they come in bursts) |
| `duplicate 1%` | sends 1% of the packets twice |
| `corrupt 0.1%` | changes a random bit in 0.1% of the packets |
| `reorder 25% 50%` | sends 25% of the packets immediately, the rest delayed (needs a `delay`) |
| `rate 1mbit` | limits the speed by holding packets back, a simple bandwidth cap |

Options combine in one command, like `netem delay 50ms loss 5% duplicate 1%`. Loss shows up in the summary of `ping`, in `% packet loss`. With 10% loss and only ten pings you may see anything from 0% to 30%, because it's random: use several hundred pings (`ping -c 300 -i 0.01 -q`: `-i` sets the interval in seconds, and ordinary users may go down to 0.002) to see the figure converge on the setting.

```console verify=output
$ sudo ip netns exec an-demo-a tc qdisc replace dev an-dta root handle 1: netem loss 20%
$ sudo ip netns exec an-demo-a tc qdisc show dev an-dta | cut -d' ' -f1-4,7- | tr -s ' '
qdisc netem 1: root limit 1000 loss 20%
$ sudo ip netns exec an-demo-a tc qdisc del dev an-dta root
$ sudo ip netns exec an-demo-a tc qdisc show dev an-dta | awk '{print $1, $2}'
qdisc noqueue
```

::exercise[add-loss]

## tbf: limiting the rate

To cap bandwidth you need a qdisc that releases packets at a steady speed, and the classic one is the **token bucket filter**, `tbf`. A bucket receives **tokens** at the configured rate, one token per byte. A packet can only leave when the bucket holds enough tokens for it; otherwise it waits in the queue. Three numbers define it:

- `rate`: the speed at which tokens arrive, so the sustained speed. `8mbit` is eight million bits per second, 1,000,000 bytes per second.
- `burst`: the size of the bucket in bytes. A packet burst up to this size can leave at once. It must hold at least the tokens that arrive in one kernel timer tick (the rate divided by `HZ`), or packets can never get through at the full rate. Tens of kilobytes are right for megabit rates.
- `latency` (or `limit`, the queue size in bytes): how long a packet may wait for tokens before it's dropped. Dropped packets are how TCP learns to slow down.

```console verify=output
$ sudo ip netns exec an-demo-a tc qdisc add dev an-dta root handle 1: tbf rate 8mbit burst 32kb latency 400ms
$ sudo ip netns exec an-demo-a tc qdisc show dev an-dta | cut -d' ' -f1-4,7- | tr -s ' '
qdisc tbf 1: root rate 8Mbit burst 32Kb lat 400ms
$ sudo ip netns exec an-demo-a tc qdisc del dev an-dta root
```

To feel the effect, download a file from a web server through the limited interface. The next commands serve a 1.5 MB file from `an-demo-b` and fetch it from `an-demo-a`. A qdisc shapes what *leaves* its interface, and the file's data leaves the *server*, so the limit must go on the server's interface `an-dtb`. First the unshaped speed, then with the limit on the right end, then, to show the common mistake, with the limit on the wrong end:

```console verify=output
$ sudo mkdir -p /tmp/an-demo-www && sudo head -c 1500000 /dev/zero | sudo tee /tmp/an-demo-www/big.bin > /dev/null
$ sudo ip netns exec an-demo-b setsid python3 -m http.server 8000 --directory /tmp/an-demo-www > /dev/null 2>&1 < /dev/null &
$ sleep 1
$ sudo ip netns exec an-demo-a curl -s -o /dev/null -w '%{speed_download}' http://10.95.0.2:8000/big.bin | awk '{print ($1 > 3000000) ? "fast" : "slow"}'
fast
$ sudo ip netns exec an-demo-b tc qdisc add dev an-dtb root tbf rate 8mbit burst 32kb latency 400ms
$ sudo ip netns exec an-demo-a curl -s -o /dev/null -w '%{speed_download}' http://10.95.0.2:8000/big.bin | awk '{print ($1 > 600000 && $1 < 1200000) ? "limited to about 8 mbit/s" : "unexpected"}'
limited to about 8 mbit/s
$ sudo ip netns exec an-demo-b tc qdisc del dev an-dtb root
$ sudo ip netns exec an-demo-a tc qdisc add dev an-dta root tbf rate 8mbit burst 32kb latency 400ms
$ sudo ip netns exec an-demo-a curl -s -o /dev/null -w '%{speed_download}' http://10.95.0.2:8000/big.bin | awk '{print ($1 > 3000000) ? "not limited at all" : "limited"}'
not limited at all
```

The last test is the typical mistake. Shaping the client's interface only slows down the client's own small requests; the 1.5 MB of data comes back through the unshaped server end. When a limit "does nothing", ask first: *which interface does this traffic leave through?*

(The first line of the block writes the test file with `tee`, because `sudo` only elevates the command, not the redirect. The `&` puts the server in the background, and `setsid` detaches it from your terminal.)

Clean up the demo: stop the server with `ip netns pids`, which lists the processes inside the namespace, piped to `xargs -r sudo kill` (`xargs` turns the list into arguments for `kill`, and `-r` skips the call when the list is empty), and remove the namespaces:

```console verify=output
$ sudo ip netns pids an-demo-b | xargs -r sudo kill
$ sudo ip netns del an-demo-a
$ sudo ip netns del an-demo-b
```

::exercise[rate-limit]

## Classes and filters

With a classless qdisc the whole interface is treated alike. To give one kind of traffic its own treatment, you use a classful qdisc, such as `htb` (hierarchical token bucket), which is `tbf` with classes: each class gets a guaranteed `rate` and may borrow up to `ceil` when others are idle. The commands build a tree, then a filter sends traffic to a class (shown here, not run):

```bash
# a root htb qdisc; traffic that no filter claims goes to class 1:20
sudo tc qdisc add dev NAME root handle 1: htb default 20
# class 1:10 guarantees 6 mbit, class 1:20 guarantees 2 mbit and may use up to 8
sudo tc class add dev NAME parent 1: classid 1:10 htb rate 6mbit ceil 6mbit
sudo tc class add dev NAME parent 1: classid 1:20 htb rate 2mbit ceil 8mbit
# web traffic (TCP or UDP port 80) goes to class 1:10
sudo tc filter add dev NAME parent 1: protocol ip prio 1 u32 match ip dport 80 0xffff flowid 1:10
```

`1:10` is `handle:class` (hexadecimal). `u32` is a filter that matches header bytes; `match ip dport 80 0xffff` matches the destination port 80 under the mask `0xffff`. Add leaf qdiscs (`tc qdisc add dev NAME parent 1:10 handle 10: netem delay 20ms`) and you can give each class different behaviour. `tc class show dev NAME` and `tc filter show dev NAME` print the tree. This is the toolkit behind QoS (quality of service) on routers and bandwidth limits on shared hosts.

## Slowing your real link

Everything above worked on virtual cables, but nothing stops you from using `tc` on the container's `eth0`, your real link to the `peer`:

```bash
ping -c 4 -q peer
sudo tc qdisc add dev eth0 root netem delay 80ms
ping -c 4 -q peer
curl -s -o /dev/null -w '%{time_total}\n' http://peer/
sudo tc qdisc del dev eth0 root
```

The second `ping` takes about 80 ms longer, and so does each step of every connection: `curl` needs a round trip for TCP, then one for the request. That is how you find out whether a program survives a slow, lossy network without leaving your desk. Don't forget the last line: SSH to the peer, and anything else using `eth0`, stays slow until you delete the qdisc. (Reset Lesson removes it too.)

## What you learned

- Every interface has a **qdisc** that queues what it sends. `tc qdisc add|change|replace|del dev NAME root …` manages it; `tc qdisc show` and `tc -s qdisc show` display it and its counters. Qdiscs shape **egress** only.
- **netem** emulates bad links: `delay 100ms 10ms`, `loss 10%`, `duplicate`, `corrupt`, `reorder` and `rate`. A ping's round trip takes the delay of each interface its packets leave through.
- **tbf** limits the rate with a token bucket: `rate`, `burst` (big enough for rate/HZ) and `latency`. Put it on the interface the data *leaves* through, or nothing changes.
- Classful qdiscs such as **htb** add classes and **filters** to treat kinds of traffic differently.
- Measure before and after: `ping -c N -q` for latency and loss, `curl -w '%{speed_download}'` for throughput, and `tc -s` for what the qdisc did.
