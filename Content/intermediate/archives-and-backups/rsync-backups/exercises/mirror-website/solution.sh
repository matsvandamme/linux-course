set -euo pipefail
cd /home/learner/lessons/rsync-backups
rsync -a --delete website/ mirror/
