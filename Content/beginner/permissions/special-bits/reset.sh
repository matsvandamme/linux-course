set -euo pipefail
# Remove the crew group created by the shared-folder setup (this also drops the learner's membership).
if getent group crew >/dev/null; then
    groupdel crew
fi
rm -f /var/lib/linuxcourse/special-bits-umask
