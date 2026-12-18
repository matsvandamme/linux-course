set -euo pipefail
cd /home/learner/lessons/job-control
setsid nohup ./keeper </dev/null >/dev/null 2>&1 &
sleep 0.5
