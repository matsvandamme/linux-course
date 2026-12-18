set -euo pipefail
# Undo the managing-services lesson: nginx, dnsmasq and postfix back to installed-but-disabled,
# ssh back to socket activation, the extra nginx site removed.
rm -f /etc/nginx/conf.d/sd-status.conf /var/lib/linuxcourse/systemd-nginx-pid
for unit in nginx.service dnsmasq.service postfix.service ssh.service; do
    systemctl unmask "$unit" >/dev/null 2>&1 || true
done
systemctl stop 'postfix@*.service' >/dev/null 2>&1 || true
for unit in nginx.service dnsmasq.service postfix.service ssh.service; do
    systemctl disable --now "$unit" >/dev/null 2>&1 || true
done
systemctl unmask ssh.socket >/dev/null 2>&1 || true
systemctl enable --now ssh.socket >/dev/null 2>&1 || true
systemctl daemon-reload
systemctl reset-failed >/dev/null 2>&1 || true
