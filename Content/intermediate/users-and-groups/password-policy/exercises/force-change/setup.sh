set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace password-policy
getent passwd bob >/dev/null || useradd -m -s /bin/bash bob
echo 'bob:practice-bob-passphrase' | chpasswd 2>/dev/null
