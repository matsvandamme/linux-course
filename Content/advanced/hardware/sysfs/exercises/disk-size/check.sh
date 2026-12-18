set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
answer_file=$LEARNER_HOME/lessons/sysfs/vda-bytes

[ -r /sys/block/vda/size ] || fail "This machine has no disk called vda, so this exercise can't be checked here."
sectors=$(cat /sys/block/vda/size)
truth=$(( sectors * 512 ))

[ -f "$answer_file" ] || fail "There's no file called vda-bytes in ~/lessons/sysfs yet."
answer=$(tr -d '[:space:]' < "$answer_file")
[ -n "$answer" ] || fail "vda-bytes is empty. Write the disk's size in bytes into it."
[[ $answer =~ ^[0-9]+$ ]] || fail "vda-bytes should contain only a number of bytes, without units; it contains \"$answer\"."
[ "$answer" = "$truth" ] && pass "Right: $sectors sectors of 512 bytes is $truth bytes. lsblk -b does exactly this sum."
[ "$answer" = "$sectors" ] && fail "That's the raw number from the size file, which counts 512-byte sectors. Convert it to bytes."
fail "$answer isn't vda's size in bytes. Read /sys/block/vda/size and remember what unit it uses."
