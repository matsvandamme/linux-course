set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=/home/learner/lessons/special-bits
mask=$(awk '{ print $NF }' "$ws/policy.txt")
umask "$mask"
rm -rf "$ws/report.txt" "$ws/drafts"
touch "$ws/report.txt"
mkdir "$ws/drafts"
# The terminal shell keeps the umask; simulate one that inherited it.
simulate_terminal_in "$ws"
