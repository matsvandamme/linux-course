set -euo pipefail
# Daemons the setups start: sshd and the "admin panel" on port 8080.
pkill -KILL -x sshd 2>/dev/null || true
pkill -KILL -f 'socat TCP-LISTEN:8080' 2>/dev/null || true
rm -rf /run/sshd /run/sshd.pid

# ufw: back to its installation defaults (disabled), without the backup copies reset leaves.
ufw --force reset >/dev/null 2>&1 || true
rm -f /etc/ufw/*.rules.[0-9]*_[0-9]* /etc/ufw/*.init.[0-9]*_[0-9]*

# nftables: delete every table except Docker's "ip nat", which holds the container's DNS rules.
nft list tables 2>/dev/null | while read -r _ family name; do
    if [ "$family $name" != "ip nat" ]; then nft delete table "$family" "$name" 2>/dev/null || true; fi
done
# If someone flushed the whole ruleset, Docker's DNS rules are gone: restore them from the copy.
snapshot=/var/lib/linuxcourse/security-firewall-nat.nft
install -d -m 700 /var/lib/linuxcourse
if nft list table ip nat 2>/dev/null | grep 'DOCKER_OUTPUT' >/dev/null; then
    nft list table ip nat > "$snapshot"
elif [ -f "$snapshot" ]; then
    nft list table ip nat >/dev/null 2>&1 && nft delete table ip nat
    nft -f "$snapshot"
fi

# The packaged /etc/nftables.conf, in case it was overwritten.
cat > /etc/nftables.conf.sec-new <<'CONF'
#!/usr/sbin/nft -f

flush ruleset

table inet filter {
	chain input {
		type filter hook input priority filter;
	}
	chain forward {
		type filter hook forward priority filter;
	}
	chain output {
		type filter hook output priority filter;
	}
}
CONF
if cmp -s /etc/nftables.conf.sec-new /etc/nftables.conf; then
    rm -f /etc/nftables.conf.sec-new
else
    chmod 755 /etc/nftables.conf.sec-new
    mv /etc/nftables.conf.sec-new /etc/nftables.conf
fi
