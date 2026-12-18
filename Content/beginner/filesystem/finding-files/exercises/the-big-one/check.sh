set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
found=$LEARNER_HOME/lessons/finding-files/found
record=/var/lib/linuxcourse/finding-files-the-big-one

[ -f "$record" ] || fail "The archive isn't set up. Use Reset Lesson to build it."
big=$(sed -n 1p "$record")
size=$(sed -n 2p "$record")
name=${big##*/}

if [ -f "$found/$name" ]; then
    [ "$(stat -c %s "$found/$name")" = "$size" ] && pass "$name, $(( size / 1048576 )) MiB, was hiding in archive/${big%/*}. find -size +1M went straight to it."
    fail "found/$name exists but isn't the same size as the original. Copy it again with cp."
fi
other=$(find "$found" -mindepth 1 -maxdepth 1 -printf '%f\n' 2>/dev/null | head -n 1)
[ -n "$other" ] && fail "$other isn't the big one: it's under a mebibyte. Search the archive with find -size +1M."
[ -d "$found" ] || fail "The found folder is missing. Create ~/lessons/finding-files/found with mkdir."
fail "The found folder is still empty."
