set -euo pipefail
# Remove the SSH password helper the setup used. The peer's own log keeps its lines.
rm -rf /var/lib/linuxcourse/logs-analysis
