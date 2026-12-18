set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh

getent passwd carol >/dev/null || fail "The account carol is missing. Use Reset Lesson to bring her back."
getent group projects >/dev/null || fail "The group projects is missing. Use Reset Lesson to recreate it."
groups=" $(id -nG carol) "
has() { case $groups in *" $1 "*) return 0 ;; *) return 1 ;; esac; }

lost=()
has audio || lost+=(audio)
has video || lost+=(video)
if has projects; then
    [ ${#lost[@]} -eq 0 ] && pass "carol is in projects and still in audio and video. -a made the difference."
    fail "carol is in projects now, but she lost ${lost[*]}: that's what -G without -a does. Add them back with usermod -aG."
fi
[ ${#lost[@]} -gt 0 ] && fail "carol has lost ${lost[*]} and isn't in projects either. Add all of them back with usermod -aG."
fail "carol isn't a member of projects yet."
