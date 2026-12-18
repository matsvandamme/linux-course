# Ports and sockets

An IP address gets a packet to the right machine. But a machine runs many programs at once: an SSH server, a web server, a DNS server, your browser. **Ports** get the data to the right program, and **sockets** are how programs ask the kernel for them. In this lesson you'll see which sockets are open on a system, talk to the peer's services by hand, and run a server of your own.

## TCP and UDP

Two transport protocols carry almost everything on top of IP:

- **TCP** (Transmission Control Protocol) is **connection-oriented**. Before any data flows, the two sides set up a connection with a three-way handshake (SYN, SYN-ACK, ACK). TCP then delivers a reliable, ordered stream of bytes: it numbers the data, acknowledges it, resends what's lost and slows down when the network is congested. SSH, HTTP and mail use TCP.
- **UDP** (User Datagram Protocol) is **connectionless**. Each datagram is sent on its own, with no handshake, no acknowledgement and no resending. It's lighter and faster, and the application deals with loss itself. DNS queries, time synchronisation (NTP) and video calls use UDP.

## Ports

A **port** is a 16-bit number, 0 to 65535, and TCP and UDP each have their own set. A connection is identified by four values: source address, source port, destination address and destination port. That's why one web server on port 80 can talk to thousands of clients at once: each client connection has a different source address or port.

- **Well-known ports** (0–1023) are assigned to standard services: 22 SSH, 25 SMTP, 53 DNS, 80 HTTP, 443 HTTPS.
- Clients don't choose their source port: the kernel picks a free **ephemeral port** from a range:

```console verify=output
$ sysctl net.ipv4.ip_local_port_range
net.ipv4.ip_local_port_range = 32768	60999
```

The mapping between service names and numbers lives in `/etc/services`, which `getent` reads like any other database:

```console verify=output
$ getent services ssh
ssh                   22/tcp
$ getent services 53/udp
domain                53/udp
```

That's how `ss` and `nc` print `ssh` or `http` instead of numbers, unless you ask for numbers with `-n`.

> [!NOTE]
> Traditionally only root may **bind** (claim) a port below 1024, so that an ordinary user can't impersonate the SSH server. The threshold is the sysctl `net.ipv4.ip_unprivileged_port_start`, normally 1024. Docker sets it to 0 inside containers, so here any user can bind any port: check with `sysctl net.ipv4.ip_unprivileged_port_start`.

## A socket is an endpoint

A **socket** is the kernel object a program uses to send and receive network data: a protocol plus a local address and port, and for a TCP connection, the remote address and port too. A server creates a socket, binds it to a port and **listens**; each client that connects gets a new, **established** socket for that one conversation.

`ss` (*socket statistics*) lists them. The classic combination is `ss -tulpn`:

- `-t` TCP and `-u` UDP sockets;
- `-l` only **listening** sockets (without it, `ss` shows established connections instead, and `-a` shows both);
- `-p` the **process** that owns each socket;
- `-n` numbers instead of service names.

```bash
ss -tulpn
```

The columns:

| Column | Meaning |
|---|---|
| `Netid` | `tcp` or `udp` |
| `State` | `LISTEN` for a TCP server socket; UDP sockets show `UNCONN`, because UDP has no connections |
| `Recv-Q`, `Send-Q` | Bytes (or, for a listener, connections) waiting in the queues; usually 0 |
| `Local Address:Port` | Where the socket is bound |
| `Peer Address:Port` | The other end; `*` while it's only listening |
| `Process` | `users:(("name",pid=…,fd=…))`, shown only for your own processes unless you use `sudo` |

On this container you'll find two sockets on `127.0.0.11`, one TCP and one UDP, on high random port numbers, with no process shown: that's Docker's embedded DNS server from the previous lesson, which runs outside the container but listens inside its network namespace. Run `sudo ss -tulpn` too and compare: as root you see every process's sockets.

The local address tells you **who can connect**:

| Bound to | Reachable from |
|---|---|
| `0.0.0.0:PORT` (IPv4) or `[::]:PORT` / `*:PORT` (IPv6 or both) | Every interface: other machines too |
| `127.0.0.1:PORT` or `[::1]:PORT` | This machine only, through loopback |
| A specific address, like `172.18.0.3:PORT` | Only through that address |

A service that "works locally but not from another machine" is very often bound to `127.0.0.1`. It's also how databases and admin interfaces are kept private on purpose.

::exercise[find-the-listener]

## TCP states

`ss -t` without `-l` shows connections, and their **State** column follows TCP's state machine. The ones you'll meet:

- **`LISTEN`**: a server waiting for connections.
- **`SYN-SENT`**: a client has sent SYN and waits. Stuck here usually means a firewall silently drops the packets.
- **`ESTAB`**: established; data can flow.
- **`TIME-WAIT`**: the side that closed first keeps the connection's four-value identity reserved for a while, so late packets of the old connection can't be mistaken for a new one. Lots of these on a busy server are normal.
- **`CLOSE-WAIT`**: the other side has closed, but the local program hasn't yet. Piles of them point at a program that doesn't close its sockets.

You can filter by state: `ss -tn state established`.

## Talking to ports with nc

`nc` (*netcat*) opens a TCP or UDP connection and connects it to your terminal: what you type is sent, and what arrives is printed. Ubuntu's `nc` is the OpenBSD version.

`-z` only tests whether the port accepts a connection, and `-w 3` gives up after 3 seconds. This `nc` reports a successful connection on stderr even without `-v` (verbose), so the examples hide that line and print their own verdict:

```console verify=output
$ nc -z -w 3 peer 22 2>/dev/null && echo open
open
$ nc -z -w 3 peer 25 2>/dev/null || echo closed
closed
```

Port 22 is open: the peer's SSH server listens there. Nothing listens on 25, so the peer's kernel answered the connection attempt with a reset (*connection refused*). Try `nc -zv peer 22 80 25` to see `nc`'s own messages.

Because HTTP is plain text, you can even speak it by hand. Send a request and let `nc` print the reply:

```console verify=output
$ printf 'GET /status HTTP/1.0\r\n\r\n' | nc -w 5 peer 80 | tail -n 1
peer is up
```

Drop the `| tail -n 1` to see the status line and headers that came before the body.

## Running a listener

With `-l`, `nc` becomes a server: it listens on the port you give and prints whatever a client sends. Give an address before the port to bind to it; without one, it binds to `0.0.0.0`. Here two listeners are started in the background, and `ss` shows the difference. (The parentheses run each `nc` in a subshell, so the shell doesn't print job numbers.)

```console verify=output
$ (nc -l 127.0.0.1 4000 < /dev/null > /dev/null 2>&1 &); (nc -l 4001 < /dev/null > /dev/null 2>&1 &); sleep 1
$ ss -Htln 'sport = :4000'
LISTEN 0      1      127.0.0.1:4000 0.0.0.0:*
$ ss -Htln 'sport = :4001'
LISTEN 0      1      0.0.0.0:4001 0.0.0.0:*
$ echo hello | nc -N 127.0.0.1 4001; sleep 1
$ ss -Htln 'sport = :4001'
$ pkill -u learner -x nc
```

`-H` drops the header line, and the filter expression after the options selects sockets by source port. The peer could reach port 4001, but never port 4000.

Notice that the listener on 4001 is gone after the first connection: a plain `nc -l` serves one client and exits. **`-k`** keeps it listening for the next one. `-N` makes the client close its side of the connection when its input ends, so the listener knows the message is complete.

To try it interactively, start a listener in the background with `&`, then connect to it:

```bash
nc -lk 5000 &
nc 127.0.0.1 5000
```

Type a line and press Return: it appears twice, once as you typed it and once printed by the listener. Press Control-C to end the client; `kill %1` stops the listener. A background job lives as long as the terminal session that started it.

::exercise[leave-listener]

## What you learned

- TCP is connection-oriented and reliable; UDP sends independent datagrams. Each has its own 65,536 ports, and `/etc/services` names the well-known ones.
- `ss -tulpn` lists listening TCP and UDP sockets with their owners; the local address shows whether a service is reachable from outside (`0.0.0.0`, `[::]`) or only locally (`127.0.0.1`).
- TCP sockets move through states such as `LISTEN`, `ESTAB` and `TIME-WAIT`; `ss -t state …` filters them.
- `nc` tests ports (`-z`), talks to services by hand, and with `-l` (and `-k`) runs a simple listener.
