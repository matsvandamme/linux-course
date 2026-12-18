set -euo pipefail
# Undo what this lesson's setups created outside the workspace.
if id -u visitor >/dev/null 2>&1; then
    userdel visitor
fi
rm -f /var/lib/linuxcourse/ownership-mystery
