set -euo pipefail
# Forget the random banner and sample description, and remove the built tree: it holds a root-owned
# device node that the learner (not root) can't always delete without sudo.
rm -f /var/lib/linuxcourse/kb-initramfs-banner /var/lib/linuxcourse/kb-initramfs-sample
rm -rf /home/learner/lessons/initramfs/root
