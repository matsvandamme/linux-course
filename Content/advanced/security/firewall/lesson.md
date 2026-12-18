# Firewalls with nftables and ufw

A firewall decides, packet by packet, what may enter, leave or pass through a machine. On Linux the deciding is done inside the kernel by **netfilter**; the tools you type are only ways to hand it rules. In this lesson you'll write a ruleset with `nft`, the native tool, then see how `ufw` builds one for you, and you'll test both the way an attacker would: from another machine, the `peer`.

Your container runs two services the lesson started: an SSH server on port 22, and an internal "admin panel" on port 8080 that nobody on the network should reach.

## Netfilter: hooks in the packet's path

The kernel offers **hooks**, fixed points in a packet's journey where rules can run:

| Hook | Packets seen |
|---|---|
| `prerouting` | every incoming packet, before the routing decision |
| `input` | packets addressed to this machine |
| `forward` | packets passing through to another machine (routers) |
| `output` | packets this machine sends |
| `postrouting` | every outgoing packet, after routing |

A server's inbound protection lives on `input`; filtering what the server itself may send happens on `output`.

## Tables, chains and rules

nftables organises rules in three levels:

- A **table** is a container with a **family**: `ip` (IPv4), `ip6` (IPv6), `inet` (both at once), plus `arp`, `bridge` and `netdev`. Use `inet` for a host firewall, so one ruleset covers IPv4 and IPv6.
- A **chain** holds rules. A *base chain* is attached to a hook and declares a `type` (`filter` for firewalling), a `priority` (lower runs first; the name `filter` means 0) and a `policy`, the verdict for packets no rule decided: `accept` or `drop`.
- A **rule** is a list of matches followed by a verdict: `accept`, `drop` (silently discard) or `reject` (discard and tell the sender).

Start by looking at what's loaded:

```console verify=output
$ sudo nft list tables
table ip nat
```

That one table belongs to Docker, not to you: it redirects the container's DNS queries to Docker's resolver. Your first own table looks like this. Note that the chain specification is quoted, because `{`, `}` and `;` mean something to the shell:

```console verify=output
$ sudo nft add table inet sec_demo
$ sudo nft add chain inet sec_demo input '{ type filter hook input priority filter; policy accept; }'
$ sudo nft add rule inet sec_demo input tcp dport 22 accept
$ sudo nft list table inet sec_demo
table inet sec_demo {
	chain input {
		type filter hook input priority filter; policy accept;
		tcp dport 22 accept
	}
}
$ sudo nft delete table inet sec_demo
```

Rules are checked from top to bottom, and the first `accept` or `drop` ends the chain. `nft add rule` appends at the end; `nft insert rule` puts a rule at the top, and `nft -a list …` shows each rule's *handle*, the number you need for `nft delete rule inet sec_demo input handle N`.

> [!WARNING]
> Never run `nft flush ruleset` in this container. It deletes **every** table, including Docker's `ip nat`, and the name `peer` stops resolving. Delete only your own table: `sudo nft delete table inet sec_fw`. (If it happens anyway, Reset Lesson restores Docker's rules.)

## A default-drop input policy

A safe host firewall denies everything inbound and then allows what's needed. Four rules do most of the work:

```text
table inet sec_fw {
	chain input {
		type filter hook input priority filter; policy drop;
		iif "lo" accept
		ct state established,related accept
		ct state invalid drop
		tcp dport 22 accept
	}
}
```

- `iif "lo" accept`: traffic on the loopback interface stays inside the machine. Here that includes the answers from Docker's DNS resolver.
- `ct state established,related accept` uses **connection tracking**, the kernel's memory of connections. Replies to connections *you* opened are `established`; helper connections such as ICMP errors are `related`. Forget this rule and a drop policy kills the replies to your own `curl` and `ssh`: everything outbound seems to hang.
- `ct state invalid drop` discards packets that fit no known connection.
- `tcp dport 22 accept` lets new SSH connections in. Everything else meets the `drop` policy, port 8080 included.

You can type each rule with `nft add rule`, or write the whole table into a file and load it in one go. `-c` checks a file without applying it, and `-f` loads it atomically: all of it or nothing.

```bash
sudo nft -c -f ~/lessons/firewall/sec_fw.nft
sudo nft -f ~/lessons/firewall/sec_fw.nft
```

Loading the same file twice *adds* the rules again. To start over, delete the table first.

### Testing from the outside

A firewall you haven't tested from another machine isn't tested. Log in to the peer (password `learner`) and knock on your own container, which the peer knows as `linuxcourse`. `nc -z` only checks whether a TCP connection opens, and `-w 3` gives up after 3 seconds:

```bash
ssh learner@peer
nc -z -w 3 linuxcourse 22
nc -z -w 3 linuxcourse 8080
exit
```

Before your firewall both succeed. After it, port 22 still connects and port 8080 times out: `drop` gives the sender no answer at all, which is why it times out rather than failing at once.

::exercise[default-drop]

## Sets, counters and output rules

A **set** is a named collection of values that rules can match in one lookup. It needs a type, such as `ipv4_addr` for addresses or `inet_service` for port numbers. Elements can be added and removed later without touching the rules:

```bash
sudo nft add set inet sec_fw blocked '{ type ipv4_addr; }'
sudo nft add element inet sec_fw blocked '{ 192.0.2.7, 198.51.100.9 }'
sudo nft insert rule inet sec_fw input ip saddr @blocked drop
```

The `@` refers to a named set. A `counter` statement in a rule counts the packets and bytes that reach it, which is the quickest way to see whether a rule matches at all: `sudo nft list chain inet sec_fw input` shows `counter packets 3 bytes 180` growing.

Filtering **outbound** traffic is part of hardening too: a compromised server that can't open web connections can't easily download more tools or send data out. An output chain usually keeps `policy accept` and blocks specific things. `reject with tcp reset` makes a blocked connection fail at once instead of hanging, which is friendlier to your own programs.

::exercise[egress-set]

## Making rules permanent

Rules live in kernel memory and vanish on reboot. On a normal Ubuntu server, `nftables.service` loads `/etc/nftables.conf` at boot (`sudo systemctl enable nftables`). The packaged file starts with `flush ruleset`, so it replaces everything, then defines an empty `inet filter` table. The usual workflow is:

```bash
sudo nft list table inet sec_fw | sudo tee -a /etc/nftables.conf
sudo nft -c -f /etc/nftables.conf
```

> [!LIMITATION]
> This container has no systemd, and loading `/etc/nftables.conf` here would flush Docker's DNS table along with everything else. Keep your rules in a file in your lesson folder, load it with `nft -f`, and treat `/etc/nftables.conf` as something you'll use on a real machine.

## ufw: a friendlier front end

**ufw**, the *uncomplicated firewall*, is Ubuntu's simple front end. You describe policy in words and ufw generates the rules. It's installed and inactive:

```console verify=output
$ sudo ufw status
Status: inactive
```

The basic commands:

```bash
sudo ufw default deny incoming
sudo ufw default allow outgoing
sudo ufw allow 22/tcp
sudo ufw enable
sudo ufw status verbose
```

- `ufw default` sets the policy per direction. Deny incoming and allow outgoing are already the defaults.
- `ufw allow 22/tcp` opens a port. `ufw allow OpenSSH` uses an *application profile* from `/etc/ufw/applications.d` (list them with `sudo ufw app list`), `ufw limit 22/tcp` also slows down repeated connection attempts, and `ufw delete allow 22/tcp` removes a rule.
- `ufw enable` activates the firewall and marks it to start at boot. Allow SSH **before** you enable it on a remote server.

ufw drives the `iptables` command, and on Ubuntu 24.04 that is `iptables-nft`, which writes nftables rules. After `ufw enable`, `sudo nft list tables` shows the new `ip filter` and `ip6 filter` tables full of `ufw-…` chains. So ufw and your own nft tables end up in the same kernel, and both are evaluated: a packet accepted by one base chain can still be dropped by another on the same hook. Pick one tool per machine.

> [!NOTE]
> `ufw` works in this container because it has the `NET_ADMIN` capability. ufw's logging writes to the kernel log, which a container can't read, so `/var/log/ufw.log` stays empty here.

::exercise[ufw-instead]

## What you learned

- Netfilter runs rules at hooks such as `input` and `output`; nftables groups them in tables (with a family), chains (type, hook, priority, policy) and rules.
- A host firewall drops by default and accepts `lo`, `ct state established,related` and the services you offer.
- Sets match many values in one rule, counters show what a rule catches, and output chains limit what the server may send.
- `ufw` generates nftables rules for you through `iptables-nft`. Test any firewall from another machine, never only from inside.
