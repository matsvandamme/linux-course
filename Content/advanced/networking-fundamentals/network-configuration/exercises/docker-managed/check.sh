set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
answer=$LEARNER_HOME/lessons/network-configuration/managed.txt

# Files under /etc that are mount points of their own (field 5 of mountinfo), as Docker sets them up.
want=$(awk '$5 ~ "^/etc/" { print $5 }' /proc/self/mountinfo | sort -u)
[ -n "$want" ] || fail "No files under /etc are mounted separately in this container. Use Reset Lesson and try again."

[ -f "$answer" ] || fail "There's no managed.txt in ~/lessons/network-configuration yet."
got=$(tr -d ' \t\r' < "$answer" | awk 'NF' | sort -u)
[ -n "$got" ] || fail "managed.txt is empty. Write one full path per line."

extra=$(comm -13 <(printf '%s\n' "$want") <(printf '%s\n' "$got") | awk 'NF')
missing=$(comm -23 <(printf '%s\n' "$want") <(printf '%s\n' "$got") | awk 'NF')
if [ -n "$extra" ]; then
    first=$(printf '%s\n' "$extra" | awk 'NR == 1')
    case $first in
        /*) fail "$first is an ordinary file of the image, not a separate mount. Check the mount points in /proc/self/mountinfo." ;;
        *) fail "\"$first\" isn't a full path. Write each file as it appears in the mount table, starting with /." ;;
    esac
fi
[ -n "$missing" ] && fail "Those are mounted by Docker, but $(printf '%s\n' "$missing" | wc -l | tr -d ' ') more file(s) under /etc are too."
pass "Right: $(printf '%s\n' "$want" | tr '\n' ' ')are written by Docker and mounted over the image's own files."
