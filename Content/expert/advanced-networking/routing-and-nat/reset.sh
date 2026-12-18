set -euo pipefail
# Shared by every lesson of advanced-networking: remove everything the module creates.
# Everything it creates is named an-* (namespaces, links, bridges) or an-*/an_* (nft tables),
# so this never touches Docker's own table "ip nat" or the container's eth0 address and routes.

# 1. Processes running inside our namespaces keep a namespace alive after "ip netns del".
for file in /run/netns/an-*; do
    [ -e "$file" ] || continue
    for pid in $(ip netns pids "${file#/run/netns/}" 2>/dev/null || true); do
        kill -KILL "$pid" 2>/dev/null || true
    done
done
sleep 0.2
for file in /run/netns/an-*; do
    [ -e "$file" ] || continue
    ip netns delete "${file#/run/netns/}" 2>/dev/null || true
done

# 2. Links in the container's own namespace (bridges, veth ends, dummies). Deleting a namespace
#    destroys its veth ends only after the kernel's asynchronous cleanup, so wait a little.
list_links() { ip -o link show | awk -F': ' '{print $2}' | sed 's/@.*//' | awk '/^an-/'; }
for _ in 1 2 3 4 5 6 7 8 9 10; do
    [ -z "$(list_links)" ] && break
    sleep 0.3
done
for link in $(list_links); do
    ip link delete "$link" 2>/dev/null || true
done

# 3. Our own nftables tables. Docker's "ip nat" must stay.
nft list tables 2>/dev/null | while read -r _ family name; do
    case $name in
        an-*|an_*) nft delete table "$family" "$name" 2>/dev/null || true ;;
    esac
done

# 4. Queueing disciplines that exercises put on eth0 (it normally has none).
tc qdisc del dev eth0 root 2>/dev/null || true

# 5. Per-namespace resolver files, scratch files and the random values the setups chose.
rm -rf /etc/netns/an-* /tmp/an-* /var/lib/linuxcourse/advanced-networking
exit 0
