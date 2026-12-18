set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace partitions
ws=$LEARNER_HOME/lessons/partitions

# Keep existing images (setup must be idempotent).
if [ -f "$ws/old.img" ] && [ -f "$ws/new.img" ]; then
    exit 0
fi
rm -f "$ws/old.img" "$ws/new.img"
truncate -s 128M "$ws/old.img" "$ws/new.img"
types=(L V)
sfdisk -q "$ws/old.img" <<TABLE
label: dos
label-id: 0x$(printf '%04x%04x' $RANDOM $RANDOM)
size=$(( 8 + RANDOM % 17 ))MiB, type=L, bootable
size=$(( 8 + RANDOM % 25 ))MiB, type=S
type=${types[$(( RANDOM % 2 ))]}
TABLE
chown learner:learner "$ws/old.img" "$ws/new.img"
