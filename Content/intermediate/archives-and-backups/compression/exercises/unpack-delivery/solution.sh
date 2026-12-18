set -euo pipefail
cd /home/learner/lessons/compression
file inbox/delivery | grep 'Zip archive' >/dev/null
unzip -q inbox/delivery -d unpacked
