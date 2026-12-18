set -euo pipefail
plan=/home/learner/lessons/routing-and-nat/masquerade-out.txt
ns=$(awk '/^The namespace/ {print $3}' "$plan")
net=$(awk '/^The namespace/ {print $5}' "$plan"); net=${net%.2/24)}
sudo ip -n "$ns" route add default via "$net.1"
sudo nft add table ip an-nat
sudo nft add chain ip an-nat postrouting '{ type nat hook postrouting priority srcnat; policy accept; }'
sudo nft add rule ip an-nat postrouting ip saddr "$net.0/24" oifname "eth0" masquerade
