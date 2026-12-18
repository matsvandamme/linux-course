set -euo pipefail
draft=/home/learner/lessons/sudoers/backup
sed -i 's|NOPASSWD /usr/bin/rsync|NOPASSWD: /usr/bin/rsync|' "$draft"
visudo -cf "$draft"
sudo install -m 0440 -o root -g root "$draft" /etc/sudoers.d/backup
