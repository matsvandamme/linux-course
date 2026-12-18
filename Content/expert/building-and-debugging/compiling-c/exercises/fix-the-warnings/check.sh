set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
src=$LEARNER_HOME/lessons/compiling-c/stats.c

[ -f "$src" ] || fail "~/lessons/compiling-c/stats.c is missing. Use Reset Lesson to get the original back."
grep -Eq '#[[:space:]]*pragma' "$src" && fail "Silencing warnings with a #pragma isn't a fix. Correct the code itself."

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
chown learner:learner "$tmp"
cp "$src" "$tmp/stats.c"
chown learner:learner "$tmp/stats.c"
log=$(cd "$tmp" && runuser -u learner -- gcc -Wall -Wextra -Werror -O2 -o stats stats.c 2>&1)
if [ $? -ne 0 ]; then
    first=$(printf '%s\n' "$log" | grep -E 'error' | head -n 1 | sed -E 's/^[^:]*:([0-9]+):[0-9]+: error: /line \1: /; s/\[-Werror=([a-z=-]+)\]/[-W\1]/')
    n=$(printf '%s\n' "$log" | grep -c ' error: ')
    fail "gcc -Wall -Wextra -Werror -O2 still stops with $n problem(s). First: ${first:-see the compiler output}."
fi

# Run it on random inputs; the answers must still be right.
for round in 1 2 3 4; do
    count=$(( 1 + RANDOM % 8 ))
    args=()
    for ((k = 0; k < count; k++)); do args+=($(( RANDOM % 1001 - 500 ))); done
    want=$(printf '%s\n' "${args[@]}" | awk 'NR == 1 { m = $1 } { s += $1; if ($1 > m) m = $1 } END { printf "sum: %d\nmax: %d\n", s, m }')
    got=$(cd "$tmp" && runuser -u learner -- ./stats "${args[@]}" 2>&1)
    [ "$got" = "$want" ] || fail "It compiles cleanly, but ./stats ${args[*]} printed \"$(printf '%s' "$got" | tr '\n' '/')\" instead of \"$(printf '%s' "$want" | tr '\n' '/')\"."
done
pass "Warning-free under -Wall -Wextra -Werror -O2, and still correct. Every one of those warnings pointed at a real bug."
