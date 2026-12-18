set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
answer=$LEARNER_HOME/lessons/perf-and-ebpf/blocked.txt
record=/var/lib/linuxcourse/pf-perf-run
pristine=/var/lib/linuxcourse/pf-perf-probe.c

[ -f "$record" ] && [ -f "$pristine" ] || fail "The probe isn't set up. Use Reset Lesson to create it."
[ -f "$answer" ] || fail "Compile and run ~/lessons/perf-and-ebpf/probe.c, then write your findings to ~/lessons/perf-and-ebpf/blocked.txt."

run=$(cat "$record")
grep -qiE "run[ \t]*[:=][ \t]*$run" "$answer" || fail "blocked.txt must contain the run id that the probe prints, as \"run: ID\". It proves you ran it here."

# What the probe really reports in this container (compiled from the pristine copy).
scratch=$(mktemp -d)
chmod 755 "$scratch"
trap 'rm -rf "$scratch"' EXIT
cp "$pristine" "$scratch/probe.c"
chmod 644 "$scratch/probe.c"
chown "$LEARNER:$LEARNER" "$scratch"
runuser -u "$LEARNER" -- gcc -o "$scratch/probe" "$scratch/probe.c" 2>/dev/null || fail "The check couldn't build the probe just now. Press Check again."
expected=$(runuser -u "$LEARNER" -- "$scratch/probe" | awk '$2 == "blocked" { print $1 }' | sort)

listed=$(grep -oE 'perf_event_open|bpf|io_uring_setup|keyctl|getrandom|epoll_create1' "$answer" | sort -u)
if [ "$listed" != "$expected" ]; then
    extra=$(comm -13 <(printf '%s\n' "$expected") <(printf '%s\n' "$listed") | tr '\n' ' ')
    missing=$(comm -23 <(printf '%s\n' "$expected") <(printf '%s\n' "$listed") | tr '\n' ' ')
    [ -n "$extra" ] && fail "These are listed but weren't blocked: $extra"
    fail "Some blocked calls are missing from blocked.txt. Run the probe again and look at every line."
fi
pass "Exactly the blocked ones. Profilers and tracers depend on perf_event_open and bpf, and a filter in front of the kernel says no before the kernel's own rules are even consulted."
