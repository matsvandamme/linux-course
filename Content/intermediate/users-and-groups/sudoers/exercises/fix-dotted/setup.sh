set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace sudoers
getent passwd bob >/dev/null || useradd -m -s /bin/bash bob
if [ ! -e /etc/sudoers.d/bob ]; then
    printf '# bob refreshes the package lists.\nbob ALL=(root) /usr/bin/apt-get update\n' > /etc/sudoers.d/bob.conf
    chown root:root /etc/sudoers.d/bob.conf
    chmod 0440 /etc/sudoers.d/bob.conf
fi
