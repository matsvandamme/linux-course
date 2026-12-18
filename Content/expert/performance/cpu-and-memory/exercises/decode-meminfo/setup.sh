set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace cpu-and-memory

file=$LEARNER_HOME/lessons/cpu-and-memory/meminfo.txt
# Keep an existing snapshot (setup must be idempotent).
[ -f "$file" ] && exit 0

total=$(( 3000000 + RANDOM * 150 ))            # kB
buffers=$(( 20000 + RANDOM % 180000 ))
cached=$(( 300000 + RANDOM * 40 ))
sreclaimable=$(( 20000 + RANDOM % 280000 ))
sunreclaim=$(( 40000 + RANDOM % 100000 ))
shmem=$(( 1000 + RANDOM % 60000 ))
free=$(( total / 8 + RANDOM * 10 ))
available=$(( free + (buffers + cached + sreclaimable) * 8 / 10 ))
swaptotal=$(( 524288 * (1 + RANDOM % 4) ))
swapfree=$(( swaptotal - (RANDOM % 100) * 1000 ))
swapcached=$(( RANDOM % 5000 ))
dirty=$(( RANDOM % 900 ))

{
    printf 'MemTotal:       %10d kB\n' "$total"
    printf 'MemFree:        %10d kB\n' "$free"
    printf 'MemAvailable:   %10d kB\n' "$available"
    printf 'Buffers:        %10d kB\n' "$buffers"
    printf 'Cached:         %10d kB\n' "$cached"
    printf 'SwapCached:     %10d kB\n' "$swapcached"
    printf 'Dirty:          %10d kB\n' "$dirty"
    printf 'Writeback:      %10d kB\n' 0
    printf 'Shmem:          %10d kB\n' "$shmem"
    printf 'SReclaimable:   %10d kB\n' "$sreclaimable"
    printf 'SUnreclaim:     %10d kB\n' "$sunreclaim"
    printf 'SwapTotal:      %10d kB\n' "$swaptotal"
    printf 'SwapFree:       %10d kB\n' "$swapfree"
} > "$file"
chown "$LEARNER:$LEARNER" "$file"
