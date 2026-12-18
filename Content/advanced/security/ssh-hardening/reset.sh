set -euo pipefail
# Stop every sshd this lesson started (the listener and any sessions).
pkill -KILL -x sshd 2>/dev/null || true
rm -f /run/sshd.pid
rm -rf /run/sshd
# Drop-ins: the directory is empty on a fresh Ubuntu container.
rm -f /etc/ssh/sshd_config.d/*.conf
# Put the main file back if it was edited.
saved=/var/lib/linuxcourse/security-ssh-hardening-sshd_config
install -d -m 700 /var/lib/linuxcourse
if [ -f "$saved" ]; then
    cmp -s "$saved" /etc/ssh/sshd_config || install -m 644 -o root -g root "$saved" /etc/ssh/sshd_config
else
    cp -p /etc/ssh/sshd_config "$saved"
fi
# Practice accounts.
for u in sec-ops sec-guest; do
    if getent passwd "$u" >/dev/null; then
        pkill -KILL -u "$u" 2>/dev/null || true
        userdel -r -f "$u" >/dev/null 2>&1 || true
    fi
    rm -rf -- "/home/$u" "/var/mail/$u"
    if getent group "$u" >/dev/null; then groupdel "$u" 2>/dev/null || true; fi
done
