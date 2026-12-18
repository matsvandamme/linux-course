set -euo pipefail
keeper=$(pgrep -o -u learner -x pi-keeper)
zombies() { ps -o stat=,ppid= -u learner | awk -v p="$keeper" '$1 ~ /^Z/ && $2 == p { n++ } END { print n + 0 }'; }
# One signal at a time: standard signals don't queue, so a burst may be merged into one.
for _ in $(seq 20); do
    [ "$(zombies)" -eq 0 ] && break
    kill -CHLD "$keeper"
    sleep 0.2
done
