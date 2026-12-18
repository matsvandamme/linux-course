set -euo pipefail
# lspci -n -d ::0200 prints "slot class: vendor:device", e.g. "00:01.0 0200: 1af4:1041 (rev 01)".
vendor=$(lspci -n -d ::0200 | awk 'NR == 1 { split($3, id, ":"); print id[1] }')
[ -n "$vendor" ]
printf '%s\n' "$vendor" > /home/learner/lessons/how-hardware-talks/net-vendor
