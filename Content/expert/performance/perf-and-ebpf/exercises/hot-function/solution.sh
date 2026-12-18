set -euo pipefail
pid=$(pgrep -u learner -x pf-spin)
for _ in $(seq 25); do
    gdb -p "$pid" -batch -ex 'info symbol $pc' 2>/dev/null | grep ' in section' || true
done | awk '{ print $1 }' | sort | uniq -c | sort -rn | awk 'NR == 1 { print $2 }' > /home/learner/lessons/perf-and-ebpf/hot.txt
