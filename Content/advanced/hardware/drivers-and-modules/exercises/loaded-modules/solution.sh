set -euo pipefail
# lsmod prints a header line, then one module per line with its name first.
lsmod | awk 'NR > 1 { print $1 }' > /home/learner/lessons/drivers-and-modules/loaded.txt
