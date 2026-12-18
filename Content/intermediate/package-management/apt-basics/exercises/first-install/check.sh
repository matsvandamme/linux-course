set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
file=$LEARNER_HOME/lessons/apt-basics/moo.txt

status=$(dpkg-query -W -f='${db:Status-Abbrev}' cowsay 2>/dev/null)
case "$status" in
    ii*) ;;
    rc*) fail "cowsay was removed again (only its record is left). Install it with sudo apt install cowsay." ;;
    *) fail "cowsay isn't installed yet. Try sudo apt install cowsay." ;;
esac
[ -e "$file" ] || fail "cowsay is installed, but there's no moo.txt in ~/lessons/apt-basics yet."
if grep -q 'command not found' "$file" 2>/dev/null || [ ! -s "$file" ]; then
    fail "moo.txt is empty. Did the shell find cowsay? Look at where the package put its program."
fi
grep -qF '(oo)' "$file" || fail "moo.txt doesn't contain a cow. Redirect cowsay's output into it with >."
pass "Moo! cowsay is installed, and you found it in /usr/games, which isn't on this terminal's PATH."
