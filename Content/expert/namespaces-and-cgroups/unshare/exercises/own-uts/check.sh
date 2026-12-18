set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh

rec=/var/lib/linuxcourse/namespaces-and-cgroups/unshare-uts-hostname
[ -f "$rec" ] || fail "The exercise isn't set up. Use Reset Lesson to prepare it."
want=$(cat "$rec")
init_uts=$(readlink /proc/1/ns/uts)

# Root can't open another user's namespace links (no CAP_SYS_PTRACE), so ask as the owner then.
found_other=0
wrong=
for dir in /proc/[0-9]*; do
    pid=${dir#/proc/}
    owner=$(stat -c %U "$dir" 2>/dev/null) || continue
    if [ "$owner" = root ]; then
        ns=$(readlink "$dir/ns/uts" 2>/dev/null) || continue
        [ -n "$ns" ] && [ "$ns" != "$init_uts" ] || continue
        found_other=1
        got=$(timeout 10 nsenter --target "$pid" --uts hostname 2>/dev/null) || continue
    else
        ns=$(runuser -u "$owner" -- readlink "$dir/ns/uts" 2>/dev/null) || continue
        [ -n "$ns" ] && [ "$ns" != "$init_uts" ] || continue
        found_other=1
        got=$(timeout 10 runuser -u "$owner" -- nsenter --target "$pid" --user --preserve-credentials --uts hostname 2>/dev/null) || continue
    fi
    if [ "$got" = "$want" ]; then
        if [ "$(hostname)" = "$want" ]; then
            fail "The container's own hostname is now $want too. Change it only inside the new namespace."
        fi
        pass "Process $pid lives in its own UTS namespace and calls itself $want. The container still says $(hostname)."
    fi
    wrong=$got
done
if [ "$found_other" = 1 ]; then
    fail "I found a process in its own UTS namespace, but its hostname is \"$wrong\" and not $want. Check the spelling of the name in uts-hostname.txt."
fi
fail "No process is running in a UTS namespace of its own. Start one with sudo unshare --uts --fork and keep it running."
