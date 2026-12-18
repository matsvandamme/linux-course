set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh

rec=/var/lib/linuxcourse/containers/rootfs-calc
[ -f "$rec" ] || fail "The exercise isn't set up. Use Reset Lesson to prepare it."
a=$(sed -n 's/^a=//p' "$rec"); b=$(sed -n 's/^b=//p' "$rec"); c=$(sed -n 's/^c=//p' "$rec")
root=$LEARNER_HOME/lessons/rootfs/dyn-rootfs
want=$(( a * b + c ))

[ -x "$root/bin/busybox" ] || fail "~/lessons/rootfs/dyn-rootfs has lost its busybox. Use Reset Lesson to rebuild it."
timeout 10 chroot "$root" /bin/sh -c 'echo ok' >/dev/null 2>&1 || fail "The base rootfs in dyn-rootfs no longer starts /bin/sh. Use Reset Lesson to rebuild it."

found=$(timeout 10 chroot "$root" /bin/sh -c 'command -v jq' 2>/dev/null)
[ -n "$found" ] || fail "There's no jq inside dyn-rootfs yet. Copy the binary, with its directory path, into it."
out=$(timeout 10 chroot "$root" /bin/sh -c "jq -n '$a * $b + $c'" 2>&1)
if [ "$out" != "$want" ]; then
    case "$out" in
        *"not found"*|*"No such file"*|*"can't execute"*|*"error while loading"*)
            fail "jq is in the rootfs but can't start inside it. Something it needs is missing: libraries or the loader. Compare ldd /usr/bin/jq with what is under dyn-rootfs." ;;
    esac
    fail "jq runs inside dyn-rootfs but printed \"$(printf '%s' "$out" | head -c 60)\" instead of $want."
fi
pass "jq runs inside dyn-rootfs and computed $a * $b + $c = $want, with its libraries and loader copied next to it."
