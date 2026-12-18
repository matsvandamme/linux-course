set -euo pipefail
n=$(cat /home/learner/lessons/unshare/user-sleep.txt)
setsid unshare --map-root-user sleep "$n" </dev/null >/dev/null 2>&1 &
sleep 1
