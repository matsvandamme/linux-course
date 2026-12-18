set -euo pipefail
# Practice accounts. Some may share UID 0 with root: never pkill those (it would kill root's
# processes), and remove them with userdel -f, which skips the "used by process" refusal.
for u in sec-ana sec-ben sec-cleo sec-dev sec-maint sec-ops2 sec-sync sec-intern sec-web; do
    if getent passwd "$u" >/dev/null; then
        uid=$(id -u "$u")
        if [ "$uid" -ne 0 ]; then pkill -KILL -u "$uid" 2>/dev/null || true; fi
        userdel -f "$u" >/dev/null 2>&1 || true
    fi
    rm -rf -- "/home/$u" "/var/mail/$u"
    if getent group "$u" >/dev/null; then groupdel "$u" 2>/dev/null || true; fi
done
# The sudoers drop-in, the planted programs and the shared directory.
rm -f /etc/sudoers.d/sec-team
rm -f /usr/local/bin/sec-locate /usr/local/bin/sec-scan /usr/local/bin/sec-indexer /usr/local/bin/sec-hello
rm -rf /srv/sec-dropbox
rm -f /var/lib/linuxcourse/security-least-privilege-*
# Put back the setuid bits of the system programs, in case one was stripped by mistake.
for f in chfn chsh gpasswd mount newgidmap newgrp newuidmap passwd su sudo umount; do
    if [ -f "/usr/bin/$f" ]; then chmod 4755 "/usr/bin/$f"; fi
done
if [ -f /usr/bin/at ]; then chmod 6755 /usr/bin/at; fi
if [ -f /usr/lib/openssh/ssh-keysign ]; then chmod 4755 /usr/lib/openssh/ssh-keysign; fi
