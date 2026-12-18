set -euo pipefail
sudo journalctl -u logs-backup.service -p warning -o json > /home/learner/lessons/journalctl/backup-warnings.json
