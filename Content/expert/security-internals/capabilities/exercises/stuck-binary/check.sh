set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/capabilities/stuck
record=/var/lib/linuxcourse/si-capabilities-secret
[ -f "$record" ] && [ -x "$ws/reader" ] || fail "The reader program isn't set up. Use Reset Lesson to create it."
want=$(cat "$record")

got=$(getcap "$ws/reader" 2>/dev/null | awk '{ $1 = ""; sub(/^ /, ""); print }')
[ -n "$got" ] || fail "reader has no file capability at all. It can't read a file that is root's alone without one."
if [ "$got" != "cap_dac_override=ep" ]; then
    out=$(runuser -u learner -- "$ws/reader" 2>&1)
    case $out in
        *"Operation not permitted"*) fail "reader still carries \"$got\" and won't even start. Is that capability in the container's bounding set? Check CapBnd, then pick one that is and that bypasses file permission checks." ;;
        *) fail "reader carries \"$got\". Which capability bypasses file read permission checks, and is available in this container?" ;;
    esac
fi
out=$(runuser -u learner -- "$ws/reader" 2>&1)
[ "$out" = "$want" ] || fail "reader has cap_dac_override=ep but didn't print the secret. Run it and read what it says."
pass "reader starts and prints the secret. cap_dac_read_search would be the textbook choice, but Docker removed it from the bounding set, so cap_dac_override had to do."
