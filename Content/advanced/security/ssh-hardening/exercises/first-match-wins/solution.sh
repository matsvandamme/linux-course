set -euo pipefail
# 10- sorts before 50-cloud-init.conf, and for most keywords sshd keeps the first value it reads.
sudo tee /etc/ssh/sshd_config.d/10-sec-hardening.conf >/dev/null <<'CONF'
PermitRootLogin no
PasswordAuthentication no
KbdInteractiveAuthentication no
MaxAuthTries 3
CONF
sudo mkdir -p /run/sshd
sudo sshd -t
