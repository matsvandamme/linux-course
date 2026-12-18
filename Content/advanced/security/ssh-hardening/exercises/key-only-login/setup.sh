set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace ssh-hardening
install -d -m 755 /run/sshd
if ! getent passwd sec-ops >/dev/null; then
    useradd -m -s /bin/bash sec-ops
    # A random password nobody knows: only a key can get in once passwords are off.
    printf 'sec-ops:%s\n' "$(head -c 18 /dev/urandom | base64)" | chpasswd 2>/dev/null
fi
