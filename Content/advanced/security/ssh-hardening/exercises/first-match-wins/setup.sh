set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace ssh-hardening
# sshd -t and sshd -T refuse to run without the privilege separation directory.
install -d -m 755 /run/sshd
saved=/var/lib/linuxcourse/security-ssh-hardening-sshd_config
install -d -m 700 /var/lib/linuxcourse
[ -f "$saved" ] || cp -p /etc/ssh/sshd_config "$saved"
# Ubuntu cloud images ship a drop-in like this one, which turns password logins back on.
if [ ! -f /etc/ssh/sshd_config.d/50-cloud-init.conf ]; then
    printf 'PasswordAuthentication yes\n' > /etc/ssh/sshd_config.d/50-cloud-init.conf
    chmod 644 /etc/ssh/sshd_config.d/50-cloud-init.conf
fi
