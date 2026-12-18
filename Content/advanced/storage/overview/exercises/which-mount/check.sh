set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/overview
record=/var/lib/linuxcourse/storage-overview-path

[ -f "$record" ] || fail "The question isn't set up. Use Reset Lesson to create it."
path=$(cat "$record")
want=$(findmnt -n -o TARGET -T "$path")
[ -f "$ws/mountpoint.txt" ] || fail "There's no mountpoint.txt in ~/lessons/overview yet."
got=$(awk 'NF { gsub(/^[ \t]+|[ \t]+$/, ""); print; exit }' "$ws/mountpoint.txt")
[ -n "$got" ] || fail "mountpoint.txt is empty."
case "$got" in "~"|"~/"*) got=$LEARNER_HOME${got#\~} ;; esac
[ "$got" = "$want" ] && pass "Yes: $path is served by the filesystem mounted at $want."
[ "$got" = "$path" ] && fail "\"$got\" is the path itself. Which mount point contains it? Use findmnt -T."
fail "\"$got\" isn't the mount point that holds $path. Try findmnt -T $path."
