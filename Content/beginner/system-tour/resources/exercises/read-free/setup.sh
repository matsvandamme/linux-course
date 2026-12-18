set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace resources

ws=$LEARNER_HOME/lessons/resources
snapshot=$ws/server-free.txt
record=/var/lib/linuxcourse/system-tour-free

# Keep an existing snapshot (setup must be idempotent); make a fresh one otherwise.
if [ -f "$record" ] && [ -f "$snapshot" ]; then
    exit 0
fi

# Made-up but self-consistent `free -m` numbers for an 8 GiB server, as procps-ng 4 computes
# them: used = total - available, and free + buff/cache is more than available.
total=7951
available=$(( 2600 + RANDOM % 2600 ))
free=$(( 180 + RANDOM % 520 ))
used=$(( total - available ))
shared=$(( 40 + RANDOM % 160 ))
cache=$(( available - free + 350 + RANDOM % 600 ))
swap_total=2047
swap_used=$(( 20 + RANDOM % 240 ))
swap_free=$(( swap_total - swap_used ))

{
    printf '%s\n' '# Saved from a (made-up) web server with: free -m'
    printf '%20s%12s%12s%12s%12s%12s\n' total used free shared buff/cache available
    printf '%-4s%16d%12d%12d%12d%12d%12d\n' Mem: "$total" "$used" "$free" "$shared" "$cache" "$available"
    printf '%-5s%15d%12d%12d\n' Swap: "$swap_total" "$swap_used" "$swap_free"
} > "$snapshot"
chown learner:learner "$snapshot"

install -d -m 700 /var/lib/linuxcourse
printf '%s %s %s %s %s\n' "$available" "$free" "$cache" "$total" "$used" > "$record"
chmod 600 "$record"
