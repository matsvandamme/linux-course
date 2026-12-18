set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh

entry=$(getent passwd alice) || fail "There's no account called alice yet."
IFS=: read -r _ _ uid _ gecos home shell <<< "$entry"

[ "$uid" -ge 1000 ] || fail "alice has UID $uid, which is in the system range. Create her as an ordinary user, without -r or --system."
[ "$shell" = /bin/bash ] || fail "alice exists, but her login shell is $shell, not /bin/bash. usermod -s can fix that."
case $gecos in
    "Alice Liddell"*) ;;
    "") fail "alice's comment field is empty. Set it to Alice Liddell with usermod -c." ;;
    *) fail "alice's comment field is \"$gecos\", not Alice Liddell." ;;
esac
[ "$home" = /home/alice ] || fail "alice's home directory is set to $home instead of /home/alice."
if [ ! -d /home/alice ]; then
    fail "alice's passwd entry points at /home/alice, but the directory doesn't exist. useradd only creates it with -m. Remove alice with userdel and try again."
fi
[ "$(stat -c %U /home/alice)" = alice ] || fail "/home/alice exists but belongs to $(stat -c %U /home/alice). A home directory should belong to its user."
[ -f /home/alice/.bashrc ] || fail "/home/alice has no .bashrc, so the files from /etc/skel weren't copied. Let useradd -m or adduser create the directory."
pass "alice is ready: UID $uid, /bin/bash, and a home directory filled from /etc/skel."
