set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace memory-pressure

ws=$LEARNER_HOME/lessons/memory-pressure
file=$ws/data.bin

# Keep an existing data file (setup must be idempotent).
[ -f "$file" ] && exit 0

# A file of random size, written to disk and then evicted from the page cache: cold.
size=$(shuf -i 24-48 -n 1)
dd if=/dev/urandom of="$file" bs=1M count="$size" status=none
chown "$LEARNER:$LEARNER" "$file"
sync "$file"
dd if="$file" iflag=nocache count=0 status=none
