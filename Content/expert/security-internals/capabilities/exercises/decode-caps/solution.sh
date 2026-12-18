set -euo pipefail
pid=$(pgrep -x si-holder | awk 'NR == 1')
ws=/home/learner/lessons/capabilities
# Print one field of /proc/<pid>/status as capability names (capsh prints "0x...=name,name").
names() { capsh --decode="$(awk -v k="$1:" '$1 == k { print $2 }' "/proc/$pid/status")" | sed 's/^[^=]*=//'; }
names CapEff > "$ws/effective.txt"
names CapBnd > "$ws/bounding.txt"
