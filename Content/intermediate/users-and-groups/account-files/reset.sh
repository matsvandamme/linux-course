set -euo pipefail
# Remove the practice accounts and groups this lesson creates.
for u in ana ben cleo dana erin frank gina; do
    if getent passwd "$u" >/dev/null; then
        pkill -KILL -u "$u" 2>/dev/null || true
        userdel -r -f "$u" >/dev/null 2>&1 || true
    fi
    rm -rf -- "/home/$u" "/var/mail/$u"
done
for g in ana ben cleo erin frank gina ops finance design support; do
    if getent group "$g" >/dev/null; then groupdel "$g"; fi
done
rm -f /var/lib/linuxcourse/account-files-uid /var/lib/linuxcourse/account-files-group /var/lib/linuxcourse/account-files-locked
