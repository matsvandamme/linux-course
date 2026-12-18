set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
conf=$LEARNER_HOME/lessons/substitution-and-xargs/conf
names=(app.conf db.conf "web server.conf")

missing=()
for n in "${names[@]}"; do
    [ -f "$conf/$n" ] || fail "$n has disappeared from conf. Use Reset Lesson to restore it, and copy rather than move."
    if [ ! -f "$conf/$n.bak" ]; then
        missing+=("$n.bak")
    elif ! cmp -s "$conf/$n" "$conf/$n.bak"; then
        fail "$n.bak doesn't have the same content as $n."
    fi
done
[ ${#missing[@]} -eq 0 ] && pass "Three backups, including the one with a space: -I takes whole lines, so the space survived."
if [ ${#missing[@]} -eq 1 ] && [ "${missing[0]}" = "web server.conf.bak" ]; then
    fail "web server.conf.bak is missing. Without -I, xargs split that name at the space."
fi
[ ${#missing[@]} -lt 3 ] && fail "Still missing: ${missing[*]}."
fail "No .bak copies in ~/lessons/substitution-and-xargs/conf yet."
