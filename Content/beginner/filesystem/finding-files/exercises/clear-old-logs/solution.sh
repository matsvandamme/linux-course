set -euo pipefail
find /home/learner/lessons/finding-files/logs -type f -name '*.log' -mtime +30 -delete
