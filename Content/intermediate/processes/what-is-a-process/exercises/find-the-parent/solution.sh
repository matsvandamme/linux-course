set -euo pipefail
courier=$(pgrep -o -u learner -x courier)
ps -o ppid= -p "$courier" | tr -d ' ' > /home/learner/lessons/what-is-a-process/parent-pid
