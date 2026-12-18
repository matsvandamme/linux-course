set -euo pipefail
{ crontab -l 2>/dev/null || true; echo '15 7 * * 1-5 /home/learner/lessons/timers/report.sh'; } | crontab -
