set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh

rec=/var/lib/linuxcourse/namespaces-and-cgroups/unshare-pid-sleep
[ -f "$rec" ] || fail "The exercise isn't set up. Use Reset Lesson to prepare it."
n=$(cat "$rec")

seen=0
for dir in /proc/[0-9]*; do
    [ -r "$dir/cmdline" ] || continue
    cmd=$(tr '\0' ' ' < "$dir/cmdline" 2>/dev/null | sed 's/ $//')
    [ "$cmd" = "sleep $n" ] || continue
    seen=1
    # NSpid lists the process's PID in each PID namespace it is visible in, outermost first.
    nspid=$(awk '/^NSpid:/ { $1 = ""; sub(/^ /, ""); print }' "$dir/status" 2>/dev/null)
    set -- $nspid
    if [ "$#" -ge 2 ] && [ "${!#}" = 1 ]; then
        pass "sleep $n is PID ${!#} in its own PID namespace (the container sees it as PID $1)."
    fi
    seen_pid=$1
done
if [ "$seen" = 1 ]; then
    fail "sleep $n is running as PID $seen_pid, in the container's own PID namespace. It needs a new one: unshare --pid --fork."
fi
fail "I can't find sleep $n running. Start it in the background and leave it running."
