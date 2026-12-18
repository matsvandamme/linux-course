set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/heredocs
conf=$ws/app.conf

[ -s "$ws/token.txt" ] || fail "token.txt is missing. Use Reset Lesson to bring it back."
token=$(cat "$ws/token.txt")
expected="[app]
user = learner
home = /home/learner
token = $token"

[ -e "$conf" ] || fail "There's no app.conf in ~/lessons/heredocs yet."
content=$(cat "$conf")
[ "$content" = "$expected" ] && pass "app.conf is right: the unquoted delimiter let the shell fill in \$(whoami), \$HOME and the token."
if grep -F -e '$HOME' -e '$USER' -e '$(' "$conf" >/dev/null; then
    fail "app.conf contains \$ expressions instead of their values. With a quoted delimiter like <<'EOF' nothing is expanded; leave it unquoted here."
fi
grep -x "token = $token" "$conf" >/dev/null || fail "The token line should be \"token = \" followed by the contents of token.txt. \$(< token.txt) inside the here-doc reads it."
[ "$(awk 'NR == 1' "$conf")" = "[app]" ] || fail "The first line of app.conf should be [app]."
fail "app.conf isn't quite right. It needs exactly four lines: [app], user = ..., home = ... and token = ..., with no extra spaces or lines."
