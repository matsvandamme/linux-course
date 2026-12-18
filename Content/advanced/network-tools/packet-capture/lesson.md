# Capturing packets

Every other tool in this module tells you what a program *thinks* happened. A packet capture shows what actually went over the wire, byte by byte. When two sides disagree ("I sent it", "I never got it"), a capture settles it. `tcpdump` is the standard command-line capture tool, and its files open in Wireshark too.

## tcpdump needs privileges

Capturing means reading every frame on an interface, so it needs the `CAP_NET_RAW` capability. As an ordinary user you get `You don't have permission to perform this capture on that device`. Use `sudo`:

```bash
tcpdump -D
sudo tcpdump -n -i eth0 -c 5
```

`-D` lists the interfaces you can capture on: `eth0` is your container's network card, `lo` the loopback interface and `any` all of them at once. The second command captures on `eth0`:

- `-i eth0` chooses the interface;
- `-n` prints addresses and ports as numbers, instead of looking up names (which is slower and itself causes DNS traffic);
- `-c 5` stops after five packets. Without `-c`, tcpdump runs until you press Control-C.

If nothing is happening on the network, it just sits there waiting. Press Control-C to stop it; the next sections show how to make traffic while it listens.

By default tcpdump switches the interface to **promiscuous mode**, so that it receives frames addressed to other machines too. `-p` turns that off. On a switched network, or a Docker bridge like this one, you only see your own traffic and broadcasts either way.

> [!NOTE]
> On Ubuntu, tcpdump started as root gives up its privileges after opening the interface and runs as the user `tcpdump` (`-Z tcpdump` is the default). That's why files it writes belong to `tcpdump`.

## Capture filters

On a busy server, an unfiltered capture is a firehose. A **capture filter**, written in the pcap filter language, describes the packets you want. libpcap compiles it to a small **BPF** program that runs in the kernel, so packets you didn't ask for are dropped before they ever reach tcpdump.

| Filter | Matches |
|---|---|
| `host peer` | packets to or from `peer` |
| `src host 172.19.0.3` | packets *from* that address |
| `port 80` | TCP or UDP port 80, in either direction |
| `dst port 22` | packets *to* port 22 |
| `tcp`, `udp`, `icmp` | one protocol |
| `net 172.19.0.0/16` | a whole network |
| `tcp port 80 and host peer` | combinations with `and`, `or`, `not` and parentheses |
| `tcp[tcpflags] & tcp-syn != 0` | TCP packets with the SYN flag set |

Put the filter in single quotes, so that the shell leaves parentheses and `&` alone:

```bash
sudo tcpdump -n -i eth0 'tcp port 80 and host peer'
sudo tcpdump -n -i eth0 'icmp or (udp and port 53)'
```

## Saving and reading capture files: -w and -r

`-w file` writes the raw packets to a **pcap file** instead of printing them, and `-r file` reads such a file later. Reading needs no privileges. A capture file keeps everything, so you can read it again with different options or filters, or copy it to a machine with Wireshark. Redirecting tcpdump's *text* output with `>` doesn't make a pcap file.

Here's the pattern for capturing your own traffic from one terminal: start tcpdump in the background with `&`, make the traffic, and `wait` for tcpdump to stop at its `-c` count:

```console verify=output
$ sudo timeout 30 tcpdump -n -i eth0 -c 4 -w /tmp/hs.pcap 'tcp port 80 and host peer' 2>/dev/null &
$ sleep 2; curl -s http://peer/status
peer is up
$ wait
$ tcpdump -n -r /tmp/hs.pcap 2>/dev/null | grep -o 'Flags \[[^]]*\]'
Flags [S]
Flags [S.]
Flags [.]
Flags [P.]
$ tcpdump -A -r /tmp/hs.pcap 2>/dev/null | grep -E '^(Host|User-Agent|Accept):'
Host: peer
User-Agent: curl/8.5.0
Accept: */*
```

`timeout 30` is a safety net that ends tcpdump if the packets never come, and `2>/dev/null` hides tcpdump's `listening on eth0` message. In your terminal, bash also prints the job number and process ID when the job starts, and `Done` when it ends. `-A` prints each packet's contents as text (unprintable bytes become dots), which reveals the HTTP request's header lines inside the fourth packet.

::exercise[capture-handshake]

## Reading a capture: the three-way handshake

Read the whole file without the `grep` and you get one line per packet. Here's a capture from one run, shortened at the `…` (your times, addresses, ports and numbers differ):

```bash
tcpdump -n -r /tmp/hs.pcap
```

```text
03:31:14.036440 IP 172.19.0.3.59678 > 172.19.0.2.80: Flags [S], seq 3179346165, win 64240, options [mss 1460,…], length 0
03:31:14.036470 IP 172.19.0.2.80 > 172.19.0.3.59678: Flags [S.], seq 150328661, ack 3179346166, win 65160, options […], length 0
03:31:14.036476 IP 172.19.0.3.59678 > 172.19.0.2.80: Flags [.], ack 1, win 63, options […], length 0
03:31:14.036503 IP 172.19.0.3.59678 > 172.19.0.2.80: Flags [P.], seq 1:74, ack 1, win 63, options […], length 73: HTTP: GET /status HTTP/1.1
```

Each line is: the time, the protocol, the **source** `address.port`, `>`, the **destination** `address.port`, then the TCP details. In `Flags [...]`, `S` is SYN, `F` FIN, `P` PSH (push the data to the application now), `R` RST and `.` is ACK. `length` is the number of payload bytes.

That's TCP's **three-way handshake** (RFC 9293, section 3.5):

1. **SYN**: the client asks to open a connection and announces its starting sequence number (here 3179346165), chosen at random. Its source port, `59678` here, is an *ephemeral* port the kernel picked for this one connection.
2. **SYN-ACK** (`[S.]`): the server agrees, announces its own starting sequence number, and acknowledges the client's: `ack 3179346166` is the client's number plus one, because the SYN itself counts as one byte.
3. **ACK** (`[.]`): the client acknowledges the server's SYN. The connection is open.

After the first exchange, tcpdump shows sequence numbers **relative** to the start, which is why the third packet says `ack 1`. Add `-S` to see the absolute numbers. The fourth packet carries the first data: bytes 1 to 73 of the stream (`seq 1:74`, length 73), the HTTP request. The rest of the capture would show the response (`[P.]` from port 80), the acknowledgements and the closing `[F.]` packets in both directions.

A refused connection looks different: a SYN answered by a single `[R.]`, a reset. A timeout is a SYN repeated a few times with nothing coming back. You saw both in the troubleshooting lesson; now you know what they look like on the wire.

::exercise[client-port]

## Filtering a capture

A capture filter on `-w` decides what gets *saved*. The same expressions after `-r` decide what gets *shown* from a file you already have:

```bash
tcpdump -n -r /tmp/hs.pcap 'tcp[tcpflags] & (tcp-syn|tcp-ack) == tcp-syn'
```

This one shows only packets with SYN set and ACK *not* set: the opening packet of each connection, a quick way to list every connection attempt in a large capture.

> [!WARNING]
> Captures can contain passwords, cookies and private data in anything sent unencrypted. Treat pcap files like secrets. SSH traffic, by contrast, is encrypted: a capture of it shows packets, sizes and timing, but no content.

::exercise[ssh-only]

## What you learned

- `sudo tcpdump -n -i eth0 -c N` captures N packets on an interface without name lookups. `-p` avoids promiscuous mode.
- Capture filters such as `'tcp port 80 and host peer'` run in the kernel as BPF, so you only get what you asked for.
- `-w file` saves raw packets in a pcap file and `-r file` reads them back, with or without a new filter. `-A` shows the payload as text.
- A TCP connection opens with SYN, SYN-ACK and ACK, each side acknowledging the other's sequence number plus one, and the client uses a temporary ephemeral port.
