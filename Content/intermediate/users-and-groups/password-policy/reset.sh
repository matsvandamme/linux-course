set -euo pipefail
# Practice accounts used by the text and the exercises.
for u in alice bob carol dave; do
    if getent passwd "$u" >/dev/null; then
        pkill -KILL -u "$u" 2>/dev/null || true
        userdel -r -f "$u" >/dev/null 2>&1 || true
    fi
    rm -rf -- "/home/$u" "/var/mail/$u"
    if getent group "$u" >/dev/null; then groupdel "$u"; fi
done
# Password-quality drop-ins (the directory doesn't exist in a fresh system).
rm -rf /etc/security/pwquality.conf.d
# Restore the policy files the lesson discusses, in case one was edited.
saved=/var/lib/linuxcourse/password-policy
install -d -m 700 /var/lib/linuxcourse "$saved"
for f in /etc/security/pwquality.conf /etc/login.defs /etc/pam.d/common-password; do
    copy=$saved/$(basename "$f")
    if [ -f "$copy" ]; then
        cmp -s "$copy" "$f" || cp -p "$copy" "$f"
    else
        cp -p "$f" "$copy"
    fi
done
