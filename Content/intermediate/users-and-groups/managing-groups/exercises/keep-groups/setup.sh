set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace managing-groups
getent passwd carol >/dev/null || useradd -m -s /bin/bash carol
getent group projects >/dev/null || groupadd projects
usermod -G audio,video carol
