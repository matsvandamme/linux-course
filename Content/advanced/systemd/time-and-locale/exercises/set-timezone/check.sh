set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh

[ -L /etc/localtime ] || fail "/etc/localtime isn't a symlink any more. timedatectl set-timezone recreates it correctly."
target=$(readlink /etc/localtime)
zone=${target#*zoneinfo/}
[ -e /etc/localtime ] || fail "/etc/localtime points to $target, which doesn't exist. Check the zone's spelling with timedatectl list-timezones."
[ "$zone" = Asia/Kolkata ] && pass "The system time zone is Asia/Kolkata, UTC+05:30. The clock didn't change, only how it's displayed: compare date and date -u."
[ "$zone" = Asia/Calcutta ] && fail "Asia/Calcutta is an old alias. Use the canonical name the exercise asks for."
[ "$zone" = Etc/UTC ] && fail "/etc/localtime still points to Etc/UTC. Setting TZ in your shell only changes that shell; change the system setting."
fail "The system time zone is $zone, not Asia/Kolkata."
