set -euo pipefail
strace -c -S calls -o /home/learner/lessons/strace/summary.txt /home/learner/lessons/strace/bin/pf-crunch >/dev/null 2>&1
