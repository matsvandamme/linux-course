set -euo pipefail
awk '$5 ~ "^/etc/" { print $5 }' /proc/self/mountinfo | sort > /home/learner/lessons/network-configuration/managed.txt
