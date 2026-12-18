set -euo pipefail
n=$(cat /home/learner/lessons/unshare/pid-sleep.txt)
setsid sudo unshare --pid --fork --mount-proc sleep "$n" </dev/null >/dev/null 2>&1 &
sleep 1
