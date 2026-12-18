set -euo pipefail
sudo journalctl -p crit -r -n 1 -o json | jq -r '._SYSTEMD_UNIT' > /home/learner/lessons/journalctl/culprit.txt
