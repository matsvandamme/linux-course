set -euo pipefail
# 1. si-dev's rule hands out a root shell: remove it (and its comment).
sudo sed -i -e '/^si-dev /d' -e '/ticket 4711/d' /etc/sudoers.d/si-ops
# 2. A world-writable directory is first in the secure_path of si-ops: close it.
sudo chmod 755 /opt/si-bin
sudo visudo -cf /etc/sudoers.d/si-ops >/dev/null
