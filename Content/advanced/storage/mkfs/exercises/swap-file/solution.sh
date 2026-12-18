set -euo pipefail
f=/home/learner/lessons/mkfs/swapfile
dd if=/dev/zero of="$f" bs=1M count=32 status=none
chmod 600 "$f"
mkswap -L spare "$f" >/dev/null
sudo chown root:root "$f"
