set -euo pipefail
cd /home/learner/lessons/core-dumps-and-valgrind/leaky
report=$(valgrind --leak-check=full ./leaky 2>&1 >/dev/null || true)
num() { printf '%s\n' "$report" | sed -n "s/^==[0-9]*== *$1: \([0-9,]*\) bytes.*/\1/p" | tr -d ','; }
printf 'definitely: %s\nindirectly: %s\nreachable: %s\n' "$(num 'definitely lost')" "$(num 'indirectly lost')" "$(num 'still reachable')" > lost.txt
