set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace filesystem-internals
img=$LEARNER_HOME/lessons/filesystem-internals/groups.img

# Keep an existing image (setup must be idempotent).
[ -f "$img" ] && exit 0
# A random block size, and an image big enough for several block groups.
case $(( RANDOM % 3 )) in
    0) bs=1024; size=48M ;;
    1) bs=2048; size=96M ;;
    *) bs=4096; size=384M ;;
esac
mkfs.ext4 -q -b "$bs" -L groups "$img" "$size" >/dev/null
chown learner:learner "$img"
