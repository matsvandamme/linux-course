set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
file=$LEARNER_HOME/lessons/disk-usage/thin.img

[ -e "$file" ] || fail "There's no thin.img in ~/lessons/disk-usage yet."
[ -f "$file" ] || fail "thin.img exists but isn't a regular file."
size=$(stat -c %s "$file")
used=$(( $(stat -c '%b * %B' "$file") ))
want=$(( 512 * 1024 * 1024 ))
if [ "$size" -ne "$want" ]; then
    fail "thin.img's apparent size is $size bytes; it should be exactly $want (512 MiB). Units matter: M means MiB here."
fi
if [ "$used" -ge $(( 1024 * 1024 )) ]; then
    fail "thin.img is 512 MiB, but it really uses $(( used / 1024 / 1024 )) MiB on disk. Make it without writing data, so it's sparse."
fi
pass "512 MiB apparent, $(( used / 1024 )) KiB allocated: a sparse file. du shows the second number, ls -l the first."
