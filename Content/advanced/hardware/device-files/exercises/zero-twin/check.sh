set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/device-files
answer_file=$ws/zero-twin

[ -d "$ws/mystery" ] || fail "The mystery folder is missing. Use Reset Lesson to create it again."
[ -f "$answer_file" ] || fail "There's no file called zero-twin in ~/lessons/device-files yet."
answer=$(tr -d '[:space:]' < "$answer_file")
answer=${answer##*/}
[ -n "$answer" ] || fail "zero-twin is empty. Write the name of one node from the mystery folder into it."
node=$ws/mystery/$answer
[ -e "$node" ] || fail "There's no node called \"$answer\" in the mystery folder. Copy the name exactly as ls shows it."
nums="$(stat -c '%Hr:%Lr' "$node")"
if [ -c "$node" ] && [ "$nums" = "1:5" ]; then
    pass "Right: $answer is a character device 1:5, so opening it reaches the same driver code as /dev/zero. The name means nothing to the kernel."
fi
if [ -b "$node" ] && [ "$nums" = "1:5" ]; then
    fail "$answer has the numbers 1:5, but it's a block device (the b in ls -l). Block 1:5 is a RAM disk, a different driver. Look for a character device."
fi
fail "$answer is $(stat -c '%F' "$node") $nums. /dev/zero is character device 1:5: compare the type letter and both numbers."
