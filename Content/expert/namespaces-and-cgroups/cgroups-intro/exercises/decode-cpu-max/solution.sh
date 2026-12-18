set -euo pipefail
awk '{ print $1 / $2 * 100 }' /home/learner/lessons/cgroups-intro/sample-cpu-max.txt > /home/learner/lessons/cgroups-intro/percent.txt
