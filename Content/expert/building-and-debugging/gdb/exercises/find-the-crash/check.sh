set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
dir=$LEARNER_HOME/lessons/gdb/ledger
record=/var/lib/linuxcourse/bd-gdb-ledger
ref=/var/lib/linuxcourse/bd-gdb-ledger-ref.c

[ -f "$record" ] && [ -f "$ref" ] || fail "This exercise's starting state is missing. Use Reset Lesson to set it up again."
[ -f "$dir/ledger.c" ] || fail "~/lessons/gdb/ledger/ledger.c is missing. Use Reset Lesson to get it back."
[ -f "$dir/diagnosis.txt" ] || fail "There's no diagnosis.txt in ~/lessons/gdb/ledger yet. Find the crash with gdb first, and write down where it happened."

# 1. The diagnosis: the function that crashed, and the name it was looking up.
want_fn=$(awk -F= '$1 == "function" { print $2 }' "$record")
want_key=$(awk -F= '$1 == "key" { print $2 }' "$record")
val() { awk -F: -v k="$1" '{ key = tolower($1); gsub(/[ \t]/, "", key) } key == k { v = $2; gsub(/[ \t\r]/, "", v); print v; exit }' "$dir/diagnosis.txt"; }
[ -n "$(val function)" ] || fail "diagnosis.txt has no \"function:\" line."
[ -n "$(val key)" ] || fail "diagnosis.txt has no \"key:\" line."
[ "$(val function)" = "$want_fn" ] || fail "The \"function:\" line is wrong. Run the program under gdb and look at frame 0 of the backtrace after the crash."
[ "$(val key)" = "$want_key" ] || fail "The function is right, but the \"key:\" isn't the value it was handed. Print the function's argument in gdb (info args)."

# 2. The fix: build the learner's source and compare it with the correct program.
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
chown learner:learner "$tmp"; chmod 755 "$tmp"
cp "$dir/ledger.c" "$tmp/ledger.c"; cp "$ref" "$tmp/ref.c"
chown learner:learner "$tmp"/*.c
if ! (cd "$tmp" && runuser -u learner -- gcc -g -O0 -o ledger ledger.c >"$tmp/gcc.log" 2>&1 && runuser -u learner -- gcc -g -O0 -o ref ref.c); then
    fail "ledger.c doesn't compile: $(grep -m1 'error' "$tmp/gcc.log" | cut -c1-120)"
fi

words_c=(food tools toys gizmo widget)
words_w=(ann bob carl dora zed yuri)
words_k=(SAVE10 SAVE20 NONE FREEBIE XMAS)
for round in 0 1 2 3; do
    in=$tmp/in$round.txt
    if [ "$round" = 0 ]; then
        cp "$dir/orders.txt" "$in" 2>/dev/null || : > "$in"
    else
        : > "$in"
        for ((k = 0; k < 10; k++)); do
            printf '%s %s %d %s\n' "${words_w[RANDOM % 6]}" "${words_c[RANDOM % 5]}" $(( 1 + RANDOM % 20 )) "${words_k[RANDOM % 5]}" >> "$in"
        done
        # Make sure all three kinds of unknown key occur.
        printf 'zed gizmo 3 FREEBIE\n' >> "$in"
    fi
    chown learner:learner "$in"
    want=$(cd "$tmp" && runuser -u learner -- ./ref "$in" 2>&1)
    got=$(cd "$tmp" && runuser -u learner -- timeout 60 ./ledger "$in" 2>&1)
    status=$?
    if [ "$status" -ge 128 ]; then
        fail "The fixed program still crashes (signal $((status - 128))) on some input. It must survive unknown customers, categories and codes."
    fi
    [ "$got" = "$want" ] || fail "ledger runs, but its output differs from what the correct program prints. The comments in the source say what each unknown name should mean."
    (cd "$tmp" && runuser -u learner -- timeout 100 valgrind -q --error-exitcode=9 --leak-check=full ./ledger "$in" >/dev/null 2>"$tmp/vg.log")
    [ $? -ne 9 ] || fail "valgrind still reports a memory error in your fixed program: $(grep -m1 -E 'Invalid|uninitialised' "$tmp/vg.log" | sed -E 's/^==[0-9]+== //')"
done
pass "Diagnosed from the backtrace ($want_fn was handed \"$want_key\"), fixed, and valgrind is silent. Each lookup that can return NULL needs its answer checked."
