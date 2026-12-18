set -euo pipefail
cd /home/learner/lessons/sed
sed -e '/^[[:space:]]*#/d' -e '/^[[:space:]]*$/d' sshd.conf > clean.conf
