set -euo pipefail
# Voluntary context switches accumulate fastest in the ticker that wakes up most often.
for p in $(pgrep -u learner -x pf-ticker); do
    echo "$(awk '/^voluntary_ctxt_switches/ { print $2 }' "/proc/$p/status") $p"
done | sort -n | tail -n 1 | awk '{ print $2 }' > /home/learner/lessons/cpu-and-memory/chatty.txt
