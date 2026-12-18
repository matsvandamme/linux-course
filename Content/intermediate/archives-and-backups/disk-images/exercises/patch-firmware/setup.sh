set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace disk-images
ws=$LEARNER_HOME/lessons/disk-images

# Material for the lesson's examples.
install -d -o learner -g learner "$ws/demo"

# A 64 KiB "firmware image" (the check rebuilds the same bytes to compare) and a 16-byte patch.
if [ ! -f "$ws/firmware.img" ]; then
    awk 'BEGIN { for (i = 0; i < 8192; i++) printf "fw%06d", i }' > "$ws/firmware.img"
    printf 'FW-VERSION-2.0.1' > "$ws/patch.bin"
    chown learner:learner "$ws/firmware.img" "$ws/patch.bin"
fi
