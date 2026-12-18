set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace password-policy
saved=/var/lib/linuxcourse/password-policy
install -d -m 700 /var/lib/linuxcourse "$saved"
for f in /etc/security/pwquality.conf /etc/login.defs /etc/pam.d/common-password; do
    [ -f "$saved/$(basename "$f")" ] || cp -p "$f" "$saved/$(basename "$f")"
done
# alice is the exercise's account; dave is the account the lesson text works with.
for u in alice dave; do
    getent passwd "$u" >/dev/null || useradd -m -s /bin/bash "$u"
    printf '%s:%s\n' "$u" "practice-$u-passphrase" | chpasswd 2>/dev/null
done
chage -m 0 -M 99999 -W 7 -I -1 -E -1 alice
