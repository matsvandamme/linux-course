set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
record=/var/lib/linuxcourse/security-least-privilege-accounts
[ -f "$record" ] || fail "The practice accounts aren't set up. Use Reset Lesson to create them."
read -r impostor empty < "$record"

extra=$(awk -F: '$3 == 0 && $1 != "root" { print $1 }' /etc/passwd)
[ -n "$extra" ] && fail "/etc/passwd still has an account other than root with UID 0. Look at the third field."
for u in sec-ana sec-ben sec-cleo sec-dev; do
    getent passwd "$u" >/dev/null || fail "$u is gone. Only the UID 0 impostor had to go; lock accounts rather than deleting their owners' work."
done
blank=$(awk -F: '$2 == "" { print $1 }' /etc/shadow | head -n 1)
[ -n "$blank" ] && fail "One account still has an empty password field in /etc/shadow, so anyone can switch to it without a password."
pass "Only root has UID 0 and no account has an empty password. ($impostor was the impostor; $empty had no password.)"
