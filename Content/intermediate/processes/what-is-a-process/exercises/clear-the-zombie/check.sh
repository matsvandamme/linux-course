set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh

lazy=$(pgrep -o -u "$LEARNER" -x lazy-parent)
zombies=$(ps -u "$LEARNER" -o stat=,comm= | awk '$1 ~ /^Z/ && $2 == "ghost" { n++ } END { print n + 0 }')

if [ -z "$lazy" ] && [ "$zombies" -eq 0 ]; then
    pass "The zombie is gone. When lazy-parent ended, PID 1 (tini) adopted ghost and collected its exit status at once."
fi
if [ "$zombies" -gt 0 ] && [ -n "$lazy" ]; then
    fail "ghost is still a zombie (state Z). It has already exited, so signals can't remove it. Look at who its parent is."
fi
if [ "$zombies" -gt 0 ]; then
    fail "ghost is still a zombie, but lazy-parent is gone. Give PID 1 a moment and press Check again."
fi
fail "lazy-parent is still running. Find the zombie with ps, then deal with its parent."
