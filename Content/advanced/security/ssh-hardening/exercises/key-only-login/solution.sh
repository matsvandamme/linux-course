set -euo pipefail
ws=/home/learner/lessons/ssh-hardening
[ -f "$ws/sec-ops_key" ] || ssh-keygen -q -t ed25519 -N '' -C 'learner for sec-ops' -f "$ws/sec-ops_key"
sudo install -d -m 700 -o sec-ops -g sec-ops /home/sec-ops/.ssh
sudo install -m 600 -o sec-ops -g sec-ops "$ws/sec-ops_key.pub" /home/sec-ops/.ssh/authorized_keys
sudo mkdir -p /run/sshd
sudo sshd -t
if [ -f /run/sshd.pid ] && sudo kill -0 "$(cat /run/sshd.pid)" 2>/dev/null; then
    sudo kill -HUP "$(cat /run/sshd.pid)"
else
    sudo /usr/sbin/sshd
fi
sleep 0.5
ssh -i "$ws/sec-ops_key" -o IdentitiesOnly=yes -o BatchMode=yes -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR sec-ops@localhost true
