set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/disk-images
fw=$ws/firmware.img

[ -f "$fw" ] || fail "firmware.img is missing. Use Reset Lesson to get it back."
printf 'FW-VERSION-2.0.1' | cmp -s - "$ws/patch.bin" || fail "patch.bin has changed. Use Reset Lesson to get the original back."
orig=$(mktemp)
trap 'rm -f "$orig"' EXIT
awk 'BEGIN { for (i = 0; i < 8192; i++) printf "fw%06d", i }' > "$orig"

size=$(stat -c %s "$fw")
if [ "$size" != 65536 ]; then
    [ "$size" = 4112 ] && fail "firmware.img shrank to 4112 bytes: dd truncated it right after the patch. Use Reset Lesson, then add conv=notrunc."
    [ "$size" -gt 65536 ] && fail "firmware.img grew to $size bytes: seek counts blocks of bs bytes, 512 by default, so the patch landed far past the end. Use Reset Lesson and set the block size too."
    fail "firmware.img is now $size bytes instead of 65536. Use Reset Lesson, then patch it without changing its size."
fi
cmp -s "$fw" "$orig" && fail "firmware.img is still the original. Write patch.bin into it at byte offset 4096."
if ! cmp -s -i 4096:0 -n 16 "$fw" "$ws/patch.bin"; then
    fail "The 16 bytes at offset 4096 aren't patch.bin. seek counts output blocks of bs bytes, so with bs=1, seek=4096 means byte 4096. Use Reset Lesson and try again."
fi
if ! cmp -s -n 4096 "$fw" "$orig" || ! cmp -s -i 4112 "$fw" "$orig"; then
    fail "patch.bin is in the right place, but other bytes changed too. Use Reset Lesson and write only patch.bin's 16 bytes."
fi
pass "Bytes 4096 to 4111 are now FW-VERSION-2.0.1, and the other 65520 bytes are untouched."
