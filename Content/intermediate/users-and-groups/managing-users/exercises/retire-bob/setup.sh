set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace managing-users
getent passwd bob >/dev/null || useradd -m -s /bin/bash -c "Bob Builder" bob
usermod -s /bin/bash bob
echo 'bob:canwefixit' | chpasswd 2>/dev/null
