set -euo pipefail
# Find the zombie, then end its parent; tini (PID 1) adopts the zombie and reaps it.
zombie=$(ps -u learner -o pid=,stat=,comm= | awk '$2 ~ /^Z/ && $3 == "ghost" { print $1; exit }')
parent=$(ps -o ppid= -p "$zombie" | tr -d ' ')
kill "$parent"
sleep 0.5
