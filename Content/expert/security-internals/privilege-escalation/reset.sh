set -euo pipefail
# Planted files and directories.
rm -rf /opt/si-tools /var/lib/si-spool /opt/si-jobs /opt/si-bin /var/log/si-app
rm -f /etc/profile.d/si-env.sh /etc/cron.d/si-rotate /etc/sudoers.d/si-ops /usr/local/bin/si-report
rm -f /var/lib/linuxcourse/si-priv-*
# Practice users (neither is UID 0).
for u in si-dev si-ops si-deploy; do
    if getent passwd "$u" >/dev/null; then
        pkill -KILL -u "$u" 2>/dev/null || true
        userdel -f "$u" >/dev/null 2>&1 || true
    fi
    if getent group "$u" >/dev/null; then groupdel "$u" 2>/dev/null || true; fi
done
# Put back the setuid bits of the system programs, in case one was stripped by mistake.
for f in chfn chsh gpasswd mount newgidmap newgrp newuidmap passwd su sudo umount; do
    if [ -f "/usr/bin/$f" ]; then chmod 4755 "/usr/bin/$f"; fi
done
