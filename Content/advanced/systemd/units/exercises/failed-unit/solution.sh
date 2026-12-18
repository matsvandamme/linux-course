set -euo pipefail
unit=$(systemctl list-units --failed --plain --no-legend | awk '$1 ~ /^sd-/ { print $1; exit }')
[ -n "$unit" ]
code=$(systemctl show -P ExecMainStatus "$unit")
printf '%s %s\n' "$unit" "$code" > /home/learner/lessons/units/failed.txt
