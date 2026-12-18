# IP addresses and subnets

Every machine that talks on a network needs an address, and every address belongs to a network. Before you look at the interfaces and routes of a real system in the next lesson, you need to be able to read an address like `192.168.1.77/26` and say, without guessing, which network it's in, how many machines fit in that network, and whether it can ever appear on the public internet.

## An IPv4 address is a 32-bit number

An IPv4 address is a single 32-bit number. Humans write it as four **octets** (8 bits each) in decimal, separated by dots: the *dotted quad*. Each octet ranges from 0 to 255, because 8 bits hold 2⁸ = 256 values.

Subnetting only makes sense in binary, so it pays to see the bits. `bc` converts between bases: `obase=2` sets the output base to binary.

```console verify=output
$ echo "obase=2; 192" | bc
11000000
$ echo "obase=2; 77" | bc
1001101
```

`bc` drops leading zeros, so 77 is really the octet `01001101`. Each bit is worth a power of two, from 128 on the left down to 1 on the right: 77 = 64 + 8 + 4 + 1.

## Network part and host part: the prefix

An address has two parts. The leading bits name the **network**, and the remaining bits name one **host** in that network. How many bits belong to the network is written after a slash: the **prefix length**, in **CIDR** notation (*Classless Inter-Domain Routing*).

`192.168.1.77/26` means that the first 26 bits are the network and the last 32 − 26 = 6 bits are the host.

The older way to say the same thing is a **subnet mask**: a 32-bit number with a 1 for every network bit and a 0 for every host bit, written as a dotted quad.

| Prefix | Mask | Host bits | Addresses |
|---|---|---|---|
| /8 | 255.0.0.0 | 24 | 16,777,216 |
| /16 | 255.255.0.0 | 16 | 65,536 |
| /20 | 255.255.240.0 | 12 | 4,096 |
| /24 | 255.255.255.0 | 8 | 256 |
| /26 | 255.255.255.192 | 6 | 64 |
| /30 | 255.255.255.252 | 2 | 4 |

A /26 mask ends in `11000000` in the last octet, which is 192: that's where `255.255.255.192` comes from.

## Network address, broadcast address and host count

With the prefix you can work out everything else:

- The **network address** has every host bit set to 0. It names the network itself.
- The **broadcast address** has every host bit set to 1. A packet sent to it goes to every host on the network.
- Neither can be given to a machine, so a network with *h* host bits has 2ʰ − 2 **usable host addresses**.

Work through `192.168.1.77/26`. Only the last octet is split, because 26 bits covers the first three octets (24 bits) plus 2 more:

- The last octet, 77, is `01 001101`: the first 2 bits are network, the last 6 are host.
- Set the 6 host bits to 0: `01 000000` = 64. The network is `192.168.1.64/26`.
- Set them to 1: `01 111111` = 127. The broadcast address is `192.168.1.127`.
- The hosts are .65 to .126: 2⁶ − 2 = 62 of them.

A shortcut that avoids binary: the **block size** in the octet that's split is 256 minus the mask value in that octet (256 − 192 = 64). Networks start at multiples of the block size (0, 64, 128, 192), so .77 falls in the one starting at .64, and the next network starts at .128, one after the broadcast address.

> [!WARNING]
> The most common mistake is forgetting the minus 2. A /24 has 256 addresses but only 254 usable hosts.

## Checking your work with ipcalc

`ipcalc` does this arithmetic and shows the bits, with a space between the network part and the host part. `-n` (`--nocolor`) turns off the colours, which the terminal would otherwise use to highlight the network bits.

```console verify=output
$ ipcalc -n 192.168.1.77/26
Address:   192.168.1.77         11000000.10101000.00000001.01 001101
Netmask:   255.255.255.192 = 26 11111111.11111111.11111111.11 000000
Wildcard:  0.0.0.63             00000000.00000000.00000000.00 111111
=>
Network:   192.168.1.64/26      11000000.10101000.00000001.01 000000
HostMin:   192.168.1.65         11000000.10101000.00000001.01 000001
HostMax:   192.168.1.126        11000000.10101000.00000001.01 111110
Broadcast: 192.168.1.127        11000000.10101000.00000001.01 111111
Hosts/Net: 62                    Class C, Private Internet
```

**HostMin** and **HostMax** are the first and last usable addresses, and the **Wildcard** is the inverted mask that some router configurations use. `-b` (`--nobinary`) hides the bit columns, and a mask can be given as a prefix or a dotted quad:

```console verify=output
$ ipcalc -n -b 10.20.30.40 255.255.240.0
Address:   10.20.30.40          
Netmask:   255.255.240.0 = 20   
Wildcard:  0.0.15.255           
=>
Network:   10.20.16.0/20        
HostMin:   10.20.16.1           
HostMax:   10.20.31.254         
Broadcast: 10.20.31.255         
Hosts/Net: 4094                  Class A, Private Internet
```

Here the split falls in the third octet: the block size is 256 − 240 = 16, so 30 falls in the network starting at 16, and the hosts run from 10.20.16.1 to 10.20.31.254.

> [!NOTE]
> The *Class A/B/C* remark is history. Before CIDR, the first bits of an address fixed its network size. Today the prefix length decides, and `ipcalc` only mentions the class for reference.

::exercise[subnet-math]

## Addresses with a special meaning

Some ranges are reserved, and you'll meet them constantly. IANA keeps the official list, the *IPv4 Special-Purpose Address Registry*:

| Range | Name | What it's for |
|---|---|---|
| `10.0.0.0/8` | Private-use (RFC 1918) | Home, office and container networks |
| `172.16.0.0/12` | Private-use (RFC 1918) | `172.16.0.0` to `172.31.255.255`; Docker usually takes its networks from here |
| `192.168.0.0/16` | Private-use (RFC 1918) | Most home routers |
| `127.0.0.0/8` | Loopback | Never leaves the machine; `127.0.0.1` is *localhost* |
| `169.254.0.0/16` | Link-local | Self-assigned when there's no DHCP server; never routed |
| `100.64.0.0/10` | Shared address space (RFC 6598) | Between an ISP's carrier-grade NAT (CGNAT) and its customers |
| `192.0.2.0/24`, `198.51.100.0/24`, `203.0.113.0/24` | Documentation | Examples in books and manuals |

**Private** addresses can be reused by any organisation, so routers on the internet don't carry them: a machine with a private address reaches the internet through **NAT** (network address translation), which swaps in a public address on the way out.

The trap is the middle range. `172.16.0.0/12` covers only 172.16 to 172.31: `172.15.0.1` and `172.32.0.1` are ordinary public addresses. Check with ipcalc, which marks RFC 1918 networks as *Private Internet*:

```console verify=output
$ ipcalc -n -b 172.20.5.9/12
Address:   172.20.5.9           
Netmask:   255.240.0.0 = 12     
Wildcard:  0.15.255.255         
=>
Network:   172.16.0.0/12        
HostMin:   172.16.0.1           
HostMax:   172.31.255.254       
Broadcast: 172.31.255.255       
Hosts/Net: 1048574               Class B, Private Internet
```

The CGNAT range `100.64.0.0/10` isn't public either, but RFC 6598 is explicit that it's *distinct from* RFC 1918 private space: it belongs to the ISP, and using it inside your own network can collide with your provider.

::exercise[private-or-not]

## IPv6: 128 bits in hexadecimal

IPv6 addresses are 128 bits long. They're written as eight groups of 16 bits, each group as four hexadecimal digits, separated by colons:

```text
2001:0db8:0000:0000:0001:0000:0000:0001
```

Two rules from RFC 4291 make that readable, and RFC 5952 turns them into one **canonical form** that every tool should print:

1. **Drop leading zeros** in each group: `0db8` becomes `db8`, and `0000` becomes `0`.
2. **Replace one run of consecutive all-zero groups with `::`**. It may appear only once, otherwise you couldn't tell how many zeros each `::` stands for. The canonical form compresses the *longest* run, takes the *first* one when two runs tie, never uses `::` for a single zero group, and writes hex digits in lowercase.

The address above has two runs of two zero groups, so the first one is compressed. Python's `ipaddress` module prints the canonical form, which makes it a handy checker:

```console verify=output
$ python3 -c 'import ipaddress; print(ipaddress.ip_address("2001:0db8:0000:0000:0001:0000:0000:0001"))'
2001:db8::1:0:0:1
$ python3 -c 'import ipaddress; print(ipaddress.ip_address("2001:0db8:0001:0000:0001:0001:0001:0001"))'
2001:db8:1:0:1:1:1:1
```

The second address has only a single zero group, which stays as `0`. Not every tool follows RFC 5952: `ipcalc 2001:0db8:0001:0000:0001:0001:0001:0001` prints `2001:db8:1::1:1:1:1`, which is a correct way of writing the same address but not the canonical one. When you compare addresses as text, in logs or scripts, canonical forms are what make two spellings match.

The prefix notation works as in IPv4. On a normal LAN the prefix is a /64: the first 64 bits name the network and the last 64 bits, the **interface identifier**, name the host. Nobody counts hosts in IPv6; a single /64 holds 2⁶⁴ addresses.

The ranges to recognise:

| Range | Name | Meaning |
|---|---|---|
| `::1/128` | Loopback | IPv6's `127.0.0.1` |
| `::/128` | Unspecified | "No address yet" |
| `fe80::/10` | Link-local | Every IPv6 interface has one; valid only on that link, so it's usually written with the interface, like `fe80::1%eth0` |
| `fc00::/7`, in practice `fd00::/8` | Unique local (ULA, RFC 4193) | IPv6's private addresses: `fd` followed by a random 40-bit global ID |
| `2000::/3` | Global unicast | Public internet addresses; IANA currently assigns only from this block |
| `ff00::/8` | Multicast | One-to-many; IPv6 has no broadcast |

`2001:db8::/32` is the IPv6 documentation prefix, which is why examples use it. `ipcalc` handles IPv6 too, but only shows the address, the prefix and the bits, without the IPv4-style host counts.

::exercise[shorten-ipv6]

## What you learned

- An IPv4 address is 32 bits; the prefix (`/26`) or the mask (`255.255.255.192`) says how many lead bits name the network.
- The network address has all host bits 0, the broadcast address has them all 1, and a network with *h* host bits has 2ʰ − 2 usable hosts.
- RFC 1918 private ranges are `10/8`, `172.16/12` and `192.168/16`; `127/8` is loopback, `169.254/16` link-local and `100.64/10` the ISP's CGNAT space.
- IPv6 addresses are 128 bits in eight hex groups; drop leading zeros and compress the longest zero run with `::`, once. `::1`, `fe80::/10`, `fd00::/8` and `2000::/3` are loopback, link-local, unique local and global.
- `ipcalc` checks the arithmetic and shows the bits.
