set -euo pipefail
cat > /home/learner/lessons/firewall/sec_fw.nft <<'RULES'
table inet sec_fw {
	chain input {
		type filter hook input priority filter; policy drop;
		iif "lo" accept
		ct state established,related accept
		ct state invalid drop
		meta l4proto { icmp, ipv6-icmp } accept
		tcp dport 22 accept
	}
}
RULES
sudo nft -c -f /home/learner/lessons/firewall/sec_fw.nft
sudo nft -f /home/learner/lessons/firewall/sec_fw.nft
