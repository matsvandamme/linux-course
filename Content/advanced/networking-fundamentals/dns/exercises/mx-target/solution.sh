set -euo pipefail
dig @peer course.test MX +short | awk '!d { sub(/\.$/, "", $2); print $2; d = 1 }' > /home/learner/lessons/dns/mx
