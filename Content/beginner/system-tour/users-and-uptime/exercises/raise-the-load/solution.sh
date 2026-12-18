set -euo pipefail
# Two CPU-hungry processes that stop by themselves, detached so they outlive this script.
for _ in 1 2; do
    setsid timeout 300 yes </dev/null >/dev/null 2>&1 &
done
# Wait (within the solution's time limit) until the 1-minute load average reaches 1.
for _ in $(seq 1 55); do
    awk '{ exit !($1 >= 1) }' /proc/loadavg && exit 0
    sleep 1
done
echo "load average stayed below 1: $(cat /proc/loadavg)" >&2
exit 1
