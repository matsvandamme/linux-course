set -euo pipefail
want=$(awk '{ print $4 }' /home/learner/lessons/scheduling/assignment.txt | tr -d '.')
case $want in
    SCHED_BATCH) flag=-b ;;
    SCHED_IDLE) flag=-i ;;
esac
chrt "$flag" -p 0 "$(pgrep -o -u learner -x pi-nightjob)"
