set -euo pipefail
# Remove every account other than root that has UID 0 (userdel needs -f: root's processes "use" UID 0).
for u in $(awk -F: '$3 == 0 && $1 != "root" { print $1 }' /etc/passwd); do
    sudo userdel -f "$u" 2>/dev/null || true
done
# Lock every account whose password field is empty.
for u in $(sudo awk -F: '$2 == "" { print $1 }' /etc/shadow); do
    sudo passwd -l "$u" >/dev/null
done
