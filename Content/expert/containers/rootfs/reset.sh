set -euo pipefail
# The workspace (including the root-owned rootfs trees) is deleted by Reset Lesson; forget the random values.
rm -f /var/lib/linuxcourse/containers/rootfs-user /var/lib/linuxcourse/containers/rootfs-calc
