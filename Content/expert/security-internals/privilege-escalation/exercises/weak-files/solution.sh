set -euo pipefail
# 1. Setuid and setgid files that no package owns.
sudo find / -xdev -type f \( -perm -4000 -o -perm -2000 \) 2>/dev/null | while read -r f; do
    dpkg -S "$f" >/dev/null 2>&1 || sudo chmod u-s,g-s "$f"
done
# 2. World-writable files under /etc.
sudo find /etc -xdev -type f -perm -0002 -exec chmod o-w {} +
