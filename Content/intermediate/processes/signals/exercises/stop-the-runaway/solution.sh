set -euo pipefail
# The busiest process in top: sort by %CPU, take the first cruncher.
pid=$(ps -u learner -o pid=,comm= --sort=-pcpu | awk '$2 == "cruncher" { print $1; exit }')
kill "$pid"
sleep 0.5
