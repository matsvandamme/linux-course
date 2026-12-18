set -euo pipefail
cd /home/learner/lessons/integrity
find site -type f -exec sha256sum {} + | sort -k 2 > site.sha256
sha256sum -c --quiet site.sha256
