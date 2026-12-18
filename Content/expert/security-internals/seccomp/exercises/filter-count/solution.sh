set -euo pipefail
pid=$(pgrep -x si-jailed | awk 'NR == 1')
awk '$1 == "Seccomp:" { m = $2 } $1 == "Seccomp_filters:" { f = $2 } $1 == "NoNewPrivs:" { n = $2 } END { print m, f, n }' \
    "/proc/$pid/status" > /home/learner/lessons/seccomp/jailed.txt
