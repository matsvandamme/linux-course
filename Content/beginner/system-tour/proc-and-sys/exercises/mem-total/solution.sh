set -euo pipefail
awk '$1 == "MemTotal:" { print $2 }' /proc/meminfo > /home/learner/lessons/proc-and-sys/memtotal.txt
