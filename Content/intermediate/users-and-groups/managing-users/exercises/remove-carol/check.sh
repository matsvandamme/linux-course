set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh

if getent passwd carol >/dev/null; then
    fail "The account carol still exists."
fi
if [ -e /home/carol ]; then
    owner=$(stat -c %u /home/carol)
    fail "carol's account is gone, but /home/carol is still there, owned by the bare number $owner. userdel only removes it with -r; delete the folder with sudo rm -r /home/carol."
fi
pass "carol and her home directory are gone."
