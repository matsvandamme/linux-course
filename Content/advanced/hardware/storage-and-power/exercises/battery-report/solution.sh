set -euo pipefail
cat > /home/learner/lessons/storage-and-power/battery.sh <<'SCRIPT'
#!/bin/bash
# Report every battery in the power_supply class: NAME CAPACITY% STATUS.
sysfs=${1:-/sys}
found=0
for supply in "$sysfs"/class/power_supply/*; do
    [ -e "$supply/type" ] || continue
    [ "$(cat "$supply/type")" = Battery ] || continue
    echo "${supply##*/} $(cat "$supply/capacity")% $(cat "$supply/status")"
    found=1
done
[ "$found" = 1 ] || echo "no battery"
SCRIPT
chmod +x /home/learner/lessons/storage-and-power/battery.sh
