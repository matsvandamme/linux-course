set -euo pipefail
pid=$(lsof -t /home/learner/lessons/monitoring/report.csv)
kill "$pid"
sleep 0.3
