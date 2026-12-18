set -euo pipefail
# Remove every practice account and group this lesson's text and exercises create.
for u in alice bob carol dave erin; do
    if getent passwd "$u" >/dev/null; then
        pkill -KILL -u "$u" 2>/dev/null || true
        userdel -r -f "$u" >/dev/null 2>&1 || true
    fi
    rm -rf -- "/home/$u" "/var/mail/$u"
done
for g in alice bob carol dave erin devs projects qa testers; do
    if getent group "$g" >/dev/null; then groupdel "$g"; fi
done
