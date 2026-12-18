# Network configuration files

`ip addr add` and `ip route add` change the network until the next reboot. To make a configuration permanent, it has to live in files that something reads at boot. Which files, and which program reads them, depends on the system: on Ubuntu that's **netplan**, which hands its configuration to **systemd-networkd** on servers or **NetworkManager** on desktops, with **systemd-resolved** looking after DNS. In this lesson you'll learn to read and write those files, and then see who configures the network in this container instead: Docker.

## netplan: one YAML file, two renderers

Ubuntu describes the network in YAML files in `/etc/netplan/`. The installer or cloud-init writes one; you edit it or add your own. A static configuration for one Ethernet interface looks like this:

```text
network:
  version: 2
  renderer: networkd
  ethernets:
    enp3s0:
      dhcp4: false
      addresses:
        - 192.168.10.20/24
      routes:
        - to: default
          via: 192.168.10.1
      nameservers:
        addresses: [192.168.10.53, 1.1.1.1]
        search: [example.lan]
```

- `version: 2` is the only format version there is.
- `renderer` chooses the program that will apply it: `networkd` (the default) or `NetworkManager`.
- Under `ethernets`, each key is an interface name, here `enp3s0`.
- `addresses` is a list in CIDR notation: address and prefix, as in the first lesson.
- The default route is a `routes` entry with `to: default` and the gateway in `via`. Older files use `gateway4:`, which netplan now marks as deprecated.
- `nameservers` sets the DNS servers and search domains.

For DHCP, the interface needs nothing more than `dhcp4: true`. YAML is strict about indentation: use spaces, never tabs, and keep each level aligned.

netplan doesn't configure anything itself. **`netplan generate`** translates the YAML into configuration for the renderer, **`netplan apply`** generates it and makes the renderer apply it, and **`netplan try`** applies it and rolls it back automatically after 120 seconds unless you confirm, which is what you want when you're logged in over the network you're changing. Files are read from `/lib/netplan`, `/etc/netplan` and `/run/netplan` in lexical order of their names, so `90-local.yaml` can override settings from `50-cloud-init.yaml`.

## systemd-networkd: .network files

With the `networkd` renderer, the configuration ends up as `.network` files for **systemd-networkd**, and on systems without netplan you write them directly. They use the same INI-like syntax as systemd units: `[Section]` headers, `Key=value` lines, and comments starting with `#` or `;`. Section and key names are case-sensitive.

```text
[Match]
Name=enp3s0

[Network]
Address=192.168.10.20/24
Gateway=192.168.10.1
DNS=192.168.10.53
DNS=1.1.1.1
Domains=example.lan
```

- **`[Match]`** decides which interfaces the file applies to. `Name=` takes interface names or shell-style globs such as `en*`; `Type=ether` or `MACAddress=` work too.
- **`[Network]`** holds the settings: `DHCP=yes` (or `ipv4`, `ipv6`, `no`), `Address=` with a prefix, `Gateway=` and `DNS=`. Each can be given more than once.
- Longer forms exist for more control: `[Address]` sections with an `Address=`, and `[Route]` sections with `Gateway=` and `Destination=`.

Files are read from `/usr/lib/systemd/network` (shipped by packages), `/run/systemd/network` (generated at runtime, which is where netplan's output goes) and `/etc/systemd/network` (yours), and only names ending in `.network` count. They're sorted by file name across all three directories, and **the first file that matches an interface wins**; later matches are ignored. That's why the names start with numbers. A file in `/etc` replaces a file of the same name in `/run` or `/usr/lib`.

systemd ships examples you can read:

```bash
cat /usr/lib/systemd/network/89-ethernet.network.example
```

On a running system, `networkctl` lists the links networkd manages and their state, and `networkctl status enp3s0` shows the details.

::exercise[networkd-file]

## systemd-resolved and the stub resolver

On a standard Ubuntu install, `/etc/resolv.conf` is not a normal file but a symbolic link to `/run/systemd/resolve/stub-resolv.conf`, and its only `nameserver` is **`127.0.0.53`**. That address is the **stub resolver** of **systemd-resolved**, a local service that collects the DNS servers of every interface (from networkd, NetworkManager or DHCP), caches answers, and forwards each question to the right upstream server. `resolvectl status` shows the real servers per interface, and `resolvectl query NAME` resolves through it.

So on a desktop or server, `cat /etc/resolv.conf` shows `127.0.0.53` and tells you very little: ask `resolvectl`. In this container the equivalent is Docker's `127.0.0.11`, which you met in the *Name resolution* lesson.

## NetworkManager on desktops

Desktops and laptops use **NetworkManager**, which handles Wi-Fi, VPNs and networks that come and go, and is what the network icon in the desktop's panel talks to. On the command line, `nmcli device status` lists the devices and `nmcli connection show` the saved connection profiles. With netplan, `renderer: NetworkManager` hands interfaces to it.

## Who configures this container?

None of these is running here. There's no systemd at all: process 1 is `tini`, a tiny init that starts the container's command and reaps finished processes. Without systemd, there's no networkd, resolved or NetworkManager to start:

```console verify=output
$ ps -p 1 -o comm=
tini
$ apt-cache policy netplan.io systemd-resolved network-manager | grep -B1 Installed
netplan.io:
  Installed: (none)
--
systemd-resolved:
  Installed: (none)
--
network-manager:
  Installed: (none)
```

```console verify=output exit=2
$ ls /etc/netplan
ls: cannot access '/etc/netplan': No such file or directory
```

Instead, **Docker** configures the network from outside, before your shell starts:

- it creates `eth0` as one end of a veth pair, gives it an address from the Docker network's subnet, and sets the default route via the bridge;
- it writes `/etc/hosts`, `/etc/resolv.conf` and `/etc/hostname`, and **mounts** each one into the container on top of the image's file.

The evidence is in the mount table. Field 5 of each line of `/proc/self/mountinfo` is the mount point:

```console verify=output
$ awk '$5 ~ "^/etc/" { print $5 }' /proc/self/mountinfo | sort
/etc/hostname
/etc/hosts
/etc/resolv.conf
```

`findmnt /etc/resolv.conf` shows where the file really comes from: a path under `/docker/containers/<container-id>/` on the Docker host's disk. Because each file is a mount point, it can be changed in place but not replaced, which is why `sed -i` fails on it with *Device or resource busy*. And because it's a plain file rather than resolved's symlink:

```console verify=output
$ stat -c '%F' /etc/resolv.conf
regular file
```

> [!LIMITATION]
> This container can't run netplan, networkd or resolved, so this lesson teaches their files without applying them. Docker owns the interfaces, and without `CAP_NET_ADMIN` they can't be changed from inside. The Expert module *Advanced networking* has a lab where you build interfaces, addresses and routes yourself.

::exercise[docker-managed]

## What you learned

- Ubuntu keeps its network configuration in netplan YAML under `/etc/netplan`; `netplan generate`, `apply` and `try` hand it to systemd-networkd or NetworkManager.
- systemd-networkd reads `.network` files with `[Match]` and `[Network]` sections; files are sorted by name and the first match wins.
- systemd-resolved runs a stub resolver on `127.0.0.53`, and `/etc/resolv.conf` usually points at it; `resolvectl` shows the real servers.
- In a container, Docker sets up `eth0` and mounts its own `/etc/hosts`, `/etc/resolv.conf` and `/etc/hostname`, which `/proc/self/mountinfo` reveals.
