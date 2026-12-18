set -euo pipefail
cd /home/learner/lessons/disk-images/recovery
gzip -t backups/disk-mon.img.gz
gunzip -c backups/disk-mon.img.gz > disk.img
sha256sum -c SHA256SUMS
