set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace switching-users
getent passwd alice >/dev/null || useradd -m -s /bin/bash -c "Alice Liddell" alice
usermod -s /bin/bash alice
echo 'alice:wonderland' | chpasswd 2>/dev/null
