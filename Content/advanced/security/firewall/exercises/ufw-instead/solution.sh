set -euo pipefail
if sudo nft list table inet sec_fw >/dev/null 2>&1; then sudo nft delete table inet sec_fw; fi
sudo ufw default deny incoming
sudo ufw allow 22/tcp
sudo ufw --force enable
