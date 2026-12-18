set -euo pipefail
# Stop every process the exercises of this lesson left in a namespace of its own, and forget the
# random values (the setups choose new ones).
rec=/var/lib/linuxcourse/namespaces-and-cgroups
for file in unshare-pid-sleep unshare-user-sleep; do
    if [ -f "$rec/$file" ]; then
        n=$(cat "$rec/$file")
        pkill -KILL -f "sleep $n" 2>/dev/null || true
    fi
done
init_uts=$(readlink /proc/1/ns/uts)
for dir in /proc/[0-9]*; do
    pid=${dir#/proc/}
    [ "$pid" = "$$" ] && continue
    ns=$(readlink "$dir/ns/uts" 2>/dev/null) || continue
    if [ -n "$ns" ] && [ "$ns" != "$init_uts" ]; then
        kill -KILL "$pid" 2>/dev/null || true
    fi
done
rm -f "$rec"/unshare-uts-hostname "$rec"/unshare-pid-sleep "$rec"/unshare-user-sleep
sleep 0.3
