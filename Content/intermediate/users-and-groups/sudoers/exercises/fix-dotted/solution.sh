set -euo pipefail
sudo mv /etc/sudoers.d/bob.conf /etc/sudoers.d/bob
sudo visudo -c >/dev/null
