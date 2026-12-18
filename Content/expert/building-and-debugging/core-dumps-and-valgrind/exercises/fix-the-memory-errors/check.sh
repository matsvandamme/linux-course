set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
src=$LEARNER_HOME/lessons/core-dumps-and-valgrind/tally/tally.c
ref=/var/lib/linuxcourse/bd-core-tally-ref.c

[ -f "$ref" ] || fail "This exercise's starting state is missing. Use Reset Lesson to set it up again."
[ -f "$src" ] || fail "~/lessons/core-dumps-and-valgrind/tally/tally.c is missing. Use Reset Lesson to get it back."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
chown learner:learner "$tmp"; chmod 755 "$tmp"
cp "$src" "$tmp/tally.c"; cp "$ref" "$tmp/ref.c"
chown learner:learner "$tmp"/*.c
if ! (cd "$tmp" && runuser -u learner -- gcc -g -O0 -o tally tally.c >"$tmp/gcc.log" 2>&1 && runuser -u learner -- gcc -g -O0 -o ref ref.c); then
    fail "tally.c doesn't compile: $(grep -m1 'error' "$tmp/gcc.log" | cut -c1-120)"
fi
for round in 1 2 3; do
    count=$(( 1 + RANDOM % 6 ))
    args=()
    for ((k = 0; k < count; k++)); do args+=($(( RANDOM % 200 ))); done
    want=$(cd "$tmp" && runuser -u learner -- ./ref "${args[@]}" 2>&1)
    got=$(cd "$tmp" && runuser -u learner -- ./tally "${args[@]}" 2>&1)
    [ "$got" = "$want" ] || fail "tally ${args[*]} prints \"$(printf '%s' "$got" | tr '\n' '/')\" instead of \"$(printf '%s' "$want" | tr '\n' '/')\". Does the program still do the same job?"
    (cd "$tmp" && runuser -u learner -- timeout 100 valgrind -q --leak-check=full --show-leak-kinds=all --errors-for-leak-kinds=all --error-exitcode=9 ./tally "${args[@]}" >/dev/null 2>"$tmp/vg.log")
    if [ $? -eq 9 ]; then
        first=$(grep -m1 -E 'Invalid|lost|uninitialised' "$tmp/vg.log" | sed -E 's/^==[0-9]+== //')
        fail "valgrind still reports a problem: ${first:-the valgrind output}. Run valgrind --leak-check=full ./tally ${args[*]} and fix what it points at."
    fi
done
pass "Output unchanged, and valgrind reports no errors and no leaks. Every malloc has exactly one free, and nothing is touched after it."
