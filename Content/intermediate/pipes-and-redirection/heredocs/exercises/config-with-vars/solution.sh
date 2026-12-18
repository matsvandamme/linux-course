set -euo pipefail
cd /home/learner/lessons/heredocs
cat > app.conf <<EOF
[app]
user = $(whoami)
home = $HOME
token = $(< token.txt)
EOF
