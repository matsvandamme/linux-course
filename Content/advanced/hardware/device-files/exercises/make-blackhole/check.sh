set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
node=$LEARNER_HOME/lessons/device-files/blackhole

[ -e "$node" ] || fail "There's no blackhole in ~/lessons/device-files yet."
[ -c "$node" ] || fail "blackhole is a $(stat -c '%F' "$node"), not a device node. Remove it with rm and create it with sudo mknod."
nums=$(stat -c '%Hr:%Lr' "$node")
[ "$nums" = "1:3" ] || fail "blackhole is a character device, but its numbers are $nums. /dev/null is major 1, minor 3. Remove it and try again."
if ! runuser -u "$LEARNER" -- bash -c 'printf "into the void\n" > "$1"' _ "$node" 2>/dev/null; then
    fail "blackhole is character device 1:3, but you can't write to it: its mode is $(stat -c '%A' "$node"). Recreate it with mknod's -m option so everyone may read and write."
fi
[ -c "$node" ] || fail "Writing to blackhole replaced it with something else. Recreate it with sudo mknod."
pass "blackhole is character device 1:3 with mode $(stat -c '%a' "$node"): whatever you write to it disappears, exactly like /dev/null."
