set -euo pipefail
pkill -x si-jailed 2>/dev/null || true
rm -rf /opt/si-seccomp
rm -f /usr/local/bin/si-idcheck
rm -f /var/lib/linuxcourse/si-seccomp-*
if getent passwd si-svc >/dev/null; then
    userdel -f si-svc >/dev/null 2>&1 || true
fi
if getent group si-svc >/dev/null; then groupdel si-svc 2>/dev/null || true; fi
