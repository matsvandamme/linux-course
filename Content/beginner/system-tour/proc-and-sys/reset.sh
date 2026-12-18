set -euo pipefail
# Stop the mystery process; its setup starts a new one in a new random directory.
pkill -u learner -f '^mystery ' || true
rm -f /var/lib/linuxcourse/system-tour-mystery
