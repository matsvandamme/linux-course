set -euo pipefail
pid=$(pgrep -o -u learner -x pi-reserve)
# The largest mapping in pmap -x: columns are Address, Kbytes, RSS, Dirty, Mode, Mapping.
read -r size rss < <(pmap -x "$pid" | awk '$1 ~ /^[0-9a-f]+$/ && $2 > max { max = $2; rss = $3 } END { print max, rss }')
printf 'reserved_mib=%s\ntouched_mib=%s\n' $((size / 1024)) $((rss / 1024)) > /home/learner/lessons/virtual-memory/reserve.txt
