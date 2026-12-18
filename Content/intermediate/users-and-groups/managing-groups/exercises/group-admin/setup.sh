set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace managing-groups
getent passwd erin >/dev/null || useradd -m -s /bin/bash erin
getent group qa >/dev/null || groupadd qa
gpasswd -A '' qa
