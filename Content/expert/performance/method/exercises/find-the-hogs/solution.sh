set -euo pipefail
ws=/home/learner/lessons/method
pids=$(pgrep -u learner -x pf-worker)

# Sample CPU ticks (utime+stime) and bytes written (write_bytes) twice, two seconds apart.
declare -A cpu0 io0 cpu1 io1
sample() {
    local -n cpu=$1 io=$2
    local p f
    for p in $pids; do
        read -r -a f < <(sed 's/^.*) //' "/proc/$p/stat")
        cpu[$p]=$(( f[11] + f[12] ))
        io[$p]=$(awk '/^write_bytes/ { print $2 }' "/proc/$p/io")
    done
}
sample cpu0 io0
sleep 2
sample cpu1 io1

cpu_pid=; best=-1
for p in $pids; do
    d=$(( cpu1[$p] - cpu0[$p] ))
    if [ "$d" -gt "$best" ]; then best=$d; cpu_pid=$p; fi
done
io_pid=; best=-1
for p in $pids; do
    [ "$p" = "$cpu_pid" ] && continue
    d=$(( io1[$p] - io0[$p] ))
    if [ "$d" -gt "$best" ]; then best=$d; io_pid=$p; fi
done
idle_pid=
for p in $pids; do
    [ "$p" = "$cpu_pid" ] || [ "$p" = "$io_pid" ] || idle_pid=$p
done
printf 'cpu: %s\nio: %s\nidle: %s\n' "$cpu_pid" "$io_pid" "$idle_pid" > "$ws/report.txt"
