set -euo pipefail
cd /home/learner/lessons/beyond-apt
tar -xzf rot13-1.0.tar.gz
cd rot13-1.0
make >/dev/null
sudo make install PREFIX=/usr/local >/dev/null
