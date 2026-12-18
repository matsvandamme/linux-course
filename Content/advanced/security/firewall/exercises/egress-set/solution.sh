set -euo pipefail
sudo nft add table inet sec_fw
sudo nft add set inet sec_fw web_ports '{ type inet_service; elements = { 80, 443 }; }'
sudo nft add chain inet sec_fw output '{ type filter hook output priority filter; policy accept; }'
sudo nft add rule inet sec_fw output tcp dport @web_ports counter reject with tcp reset
