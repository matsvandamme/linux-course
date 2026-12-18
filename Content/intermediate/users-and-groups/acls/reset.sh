set -euo pipefail
# The ACL playground and the practice accounts.
rm -rf /srv/acls
for u in alice bob; do
    if getent passwd "$u" >/dev/null; then
        pkill -KILL -u "$u" 2>/dev/null || true
        userdel -r -f "$u" >/dev/null 2>&1 || true
    fi
    rm -rf -- "/home/$u" "/var/mail/$u"
    if getent group "$u" >/dev/null; then groupdel "$u"; fi
done
