set -euo pipefail
# Processes started by the exercises (copies of sleep under their own names).
pkill -x si-holder 2>/dev/null || true
pkill -x si-target 2>/dev/null || true
rm -rf /opt/si-capabilities
rm -f /var/lib/linuxcourse/si-capabilities-*
