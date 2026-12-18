set -euo pipefail
printf 'AllowUsers sec-ops\n' | sudo tee /etc/ssh/sshd_config.d/20-sec-allow.conf >/dev/null
sudo mkdir -p /run/sshd
sudo sshd -t
if [ -f /run/sshd.pid ] && sudo kill -0 "$(cat /run/sshd.pid)" 2>/dev/null; then
    sudo kill -HUP "$(cat /run/sshd.pid)"
else
    sudo /usr/sbin/sshd
fi
sleep 0.5
