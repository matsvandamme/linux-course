set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh

rec=/var/lib/linuxcourse/namespaces-and-cgroups/unshare-user-sleep
[ -f "$rec" ] || fail "The exercise isn't set up. Use Reset Lesson to prepare it."
n=$(cat "$rec")

seen=0
for dir in /proc/[0-9]*; do
    [ -r "$dir/cmdline" ] || continue
    cmd=$(tr '\0' ' ' < "$dir/cmdline" 2>/dev/null | sed 's/ $//')
    [ "$cmd" = "sleep $n" ] || continue
    seen=1
    owner=$(stat -c %U "$dir" 2>/dev/null)
    map=$(awk '{ print $1, $2, $3 }' "$dir/uid_map" 2>/dev/null | tr '\n' ';')
    if [ "$map" = "0 1000 1;" ]; then
        pass "sleep $n runs in its own user namespace, where inside id 0 (root) is outside id 1000, $owner. Root in there owns nothing out here."
    fi
    seen_map=$map
done
if [ "$seen" = 1 ]; then
    case "${seen_map:-}" in
        "0 0 4294967295;") fail "sleep $n runs in the container's original user namespace. It needs a user namespace of its own: use unshare -r." ;;
        *) fail "sleep $n has a user namespace, but its uid_map says \"${seen_map:-empty}\", not \"0 1000 1\". Map your own user to root with -r." ;;
    esac
fi
fail "I can't find sleep $n running. Start it in the background and leave it running."
