set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
answer=$LEARNER_HOME/lessons/perf-and-ebpf/hot.txt
record=/var/lib/linuxcourse/pf-perf-spin

[ -f "$record" ] || fail "The program isn't set up. Use Reset Lesson to start it."
[ -f "$answer" ] || fail "Sample pf-spin, then write the name of its hottest function to ~/lessons/perf-and-ebpf/hot.txt."
want=$(cut -d' ' -f2 "$record")
got=$(grep -oE '[a-z_]+' "$answer" | head -n 1 || true)
[ -n "$got" ] || fail "hot.txt doesn't contain a function name."

if [ "$got" = "$want" ]; then
    pkill -KILL -u "$LEARNER" -x pf-spin 2>/dev/null
    pass "Yes: $want. That's a sampling profile: you never traced a single call, you just looked often enough to see where the time goes. pf-spin has been stopped."
fi
case $got in
    parse_input|hash_blocks|sort_records|render_page)
        fail "$got is one of the four functions, but not the busiest. Take more samples (20 or more) and count how often each function turns up." ;;
esac
fail "\"$got\" isn't one of pf-spin's functions. The sample should name a function such as the ones nm shows in ~/lessons/perf-and-ebpf/bin/pf-spin."
