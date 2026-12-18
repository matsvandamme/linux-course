set -euo pipefail
cd /home/learner/lessons/tar
tar -cf site.tar --exclude='*.log' --exclude=site/cache site
