set -euo pipefail
# This lesson starts no long-running processes. Forget the oom_kill baseline: the rerun setup records a new one.
rm -f /var/lib/linuxcourse/pi-oom-baseline
