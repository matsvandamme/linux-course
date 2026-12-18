set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace method

ws=$LEARNER_HOME/lessons/method
# Keep existing snapshots (setup must be idempotent).
if [ -f "$ws/stat-before.txt" ] && [ -f "$ws/stat-after.txt" ]; then
    exit 0
fi

# Percentages of a 5-second interval on 4 CPUs: 2000 ticks in total, so 1 % = 20 ticks (5 per CPU).
# Pick them so that they add up to exactly 100.
while :; do
    user=$(( 10 + RANDOM % 31 )); nice=$(( RANDOM % 3 )); system=$(( 5 + RANDOM % 16 ))
    iowait=$(( 3 + RANDOM % 33 )); irq=$(( RANDOM % 2 )); softirq=$(( 1 + RANDOM % 3 )); steal=$(( 1 + RANDOM % 12 ))
    idle=$(( 100 - user - nice - system - iowait - irq - softirq - steal ))
    [ "$idle" -ge 5 ] && break
done
# guest time is *also* counted inside user: a multiple of 4 ticks (so it splits evenly over the CPUs), below user's.
guest=$(( (RANDOM % (user * 5)) * 4 ))

delta=($(( user * 5 )) $(( nice * 5 )) $(( system * 5 )) $(( idle * 5 )) $(( iowait * 5 )) $(( irq * 5 )) $(( softirq * 5 )) $(( steal * 5 )) $(( guest / 4 )) 0)

before=$ws/stat-before.txt
after=$ws/stat-after.txt
: > "$before"; : > "$after"
agg_b=(0 0 0 0 0 0 0 0 0 0)
agg_a=(0 0 0 0 0 0 0 0 0 0)
body_b=; body_a=
for cpu in 0 1 2 3; do
    line_b="cpu$cpu"; line_a="cpu$cpu"
    for f in 0 1 2 3 4 5 6 7 8 9; do
        case $f in
            3) base=$(( 40000000 + RANDOM * 97 )) ;;
            0) base=$(( 900000 + RANDOM * 11 )) ;;
            4) base=$(( 20000 + RANDOM )) ;;
            8) base=$(( 1000 + RANDOM % 500 )) ;;
            9) base=0 ;;
            *) base=$(( 5000 + RANDOM )) ;;
        esac
        new=$(( base + delta[f] ))
        agg_b[f]=$(( agg_b[f] + base )); agg_a[f]=$(( agg_a[f] + new ))
        line_b+=" $base"; line_a+=" $new"
    done
    body_b+="$line_b"$'\n'; body_a+="$line_a"$'\n'
done
{ echo "cpu  ${agg_b[*]}"; printf '%s' "$body_b"; echo "ctxt $(( 700000000 + RANDOM * 1000 ))"; echo "processes $(( 90000 + RANDOM ))"; echo "procs_running 3"; echo "procs_blocked 1"; } > "$before"
{ echo "cpu  ${agg_a[*]}"; printf '%s' "$body_a"; echo "ctxt $(( 700500000 + RANDOM * 1000 ))"; echo "processes $(( 90100 + RANDOM ))"; echo "procs_running 2"; echo "procs_blocked 0"; } > "$after"
chown "$LEARNER:$LEARNER" "$before" "$after"
