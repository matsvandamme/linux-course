set -euo pipefail
# Practice accounts (end any shells still running as them first) and the www-data folder.
for u in alice bob; do
    if getent passwd "$u" >/dev/null; then
        pkill -KILL -u "$u" 2>/dev/null || true
        userdel -r -f "$u" >/dev/null 2>&1 || true
    fi
    rm -rf -- "/home/$u" "/var/mail/$u"
    if getent group "$u" >/dev/null; then groupdel "$u"; fi
done
rm -rf /srv/switch-users
