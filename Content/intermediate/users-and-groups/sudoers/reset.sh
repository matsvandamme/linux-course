set -euo pipefail
# Drop-ins this lesson's text and exercises create (never README or learner).
for f in webadmin bob bob.conf backup dave dave.conf; do
    rm -f -- "/etc/sudoers.d/$f"
done
# Put /etc/sudoers back if it was edited during the lesson.
orig=/var/lib/linuxcourse/sudoers.orig
if [ -f "$orig" ]; then
    if ! cmp -s "$orig" /etc/sudoers; then
        install -m 0440 -o root -g root "$orig" /etc/sudoers
    fi
else
    install -d -m 700 /var/lib/linuxcourse
    cp -p /etc/sudoers "$orig"
fi
for u in alice bob carol dave; do
    if getent passwd "$u" >/dev/null; then
        pkill -KILL -u "$u" 2>/dev/null || true
        userdel -r -f "$u" >/dev/null 2>&1 || true
    fi
    rm -rf -- "/home/$u" "/var/mail/$u"
    if getent group "$u" >/dev/null; then groupdel "$u"; fi
done
