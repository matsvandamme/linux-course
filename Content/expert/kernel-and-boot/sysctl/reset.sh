set -euo pipefail
# Remove the pretend vendor file, the learner's drop-ins and the random targets. Nothing in /proc/sys
# was ever changed (it is read-only here), so there are no runtime values to restore.
rm -f /usr/lib/sysctl.d/*-kb-vendor.conf /etc/sysctl.d/*kb*.conf /run/sysctl.d/*kb*.conf
rm -f /var/lib/linuxcourse/kb-sysctl-params /var/lib/linuxcourse/kb-sysctl-scope /var/lib/linuxcourse/kb-sysctl-persist
