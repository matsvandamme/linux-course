set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
f=/srv/switch-users/site/index.html

[ -d /srv/switch-users/site ] || fail "/srv/switch-users/site is missing. Use Reset Lesson to recreate it."
[ -e "$f" ] || fail "There's no index.html in /srv/switch-users/site yet."
owner=$(stat -c %U "$f")
[ "$owner" = www-data ] && pass "index.html belongs to www-data. sudo -u needed neither www-data's password nor a login shell."
fail "index.html exists but belongs to $owner. Remove it with sudo rm and create it as www-data."
