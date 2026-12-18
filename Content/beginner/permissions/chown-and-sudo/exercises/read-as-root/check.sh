set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/chown-and-sudo
record=/var/lib/linuxcourse/chown-and-sudo-secret

[ -f "$record" ] || fail "The secret isn't set up. Use Reset Lesson to create it."
code=$(cat "$record")
[ -e "$ws/code-$code" ] && pass "Code $code is right. Fun fact: you couldn't read secret.txt, but you could have deleted it, because the directory it's in is yours."
other=$(find "$ws" -maxdepth 1 -name 'code-*' -printf '%f\n' 2>/dev/null | head -n 1)
[ -n "$other" ] && fail "\"$other\" doesn't match the code in secret.txt. Remove it and copy the number exactly."
[ -f "$ws/secret.txt" ] || fail "secret.txt is gone. Use Reset Lesson to get it back."
fail "There's no code-… file in ~/lessons/chown-and-sudo yet. Try reading secret.txt with cat first, then with sudo cat."
