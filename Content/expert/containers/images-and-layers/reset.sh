set -euo pipefail
# Unmount the overlay and the tmpfs under the workspace (deepest first) before the workspace is
# deleted, and forget the random values.
ws=/home/learner/lessons/images-and-layers
awk -v ws="$ws" '{ gsub(/\\040/, " ", $5) } index($5, ws "/") == 1 || $5 == ws { print $5 }' /proc/self/mountinfo | sort -r | while read -r mp; do
    umount -l "$mp" 2>/dev/null || true
done
rm -f /var/lib/linuxcourse/containers/images-token /var/lib/linuxcourse/containers/images-overlay
