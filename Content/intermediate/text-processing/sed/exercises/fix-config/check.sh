set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/sed
orig=/var/lib/linuxcourse/text-processing/sed-app.conf
conf=$ws/app.conf
bak=$ws/app.conf.bak

[ -f "$orig" ] || fail "The exercise isn't set up. Use Reset Lesson to create app.conf."
[ -f "$conf" ] || fail "app.conf is missing from ~/lessons/sed. Use Reset Lesson to get it back."

want=$(mktemp)
trap 'rm -f "$want"' EXIT
awk '
    /^\[/ { section = $0 }
    $0 == "debug = true" { $0 = "debug = false" }
    $0 ~ /^#pool_size/ { sub(/^#/, "") }
    section == "[server]" && $0 ~ /^port = / { $0 = "port = 9090" }
    { print }
' "$orig" > "$want"

[ -s "$conf" ] || fail "app.conf is empty. Redirecting sed onto its own input, or combining -n with -i, does that. Use Reset Lesson to get it back."
cmp -s "$conf" "$orig" && fail "app.conf still has its original contents. Edit it in place with sed -i.bak."
if ! cmp -s "$conf" "$want"; then
    grep -qx 'debug = true' "$conf" && fail "app.conf still has a debug = true line. Both sections need debug = false."
    grep -q '^#pool_size' "$conf" && fail "pool_size is still commented out in app.conf."
    server_port=$(awk '/^\[/ { s = $0 } s == "[server]" && /^port = / { print $3 }' "$conf")
    db_port=$(awk '/^\[/ { s = $0 } s == "[database]" && /^port = / { print $3 }' "$conf")
    want_db=$(awk '/^\[/ { s = $0 } s == "[database]" && /^port = / { print $3 }' "$orig")
    [ "$db_port" = "$want_db" ] || fail "The [database] port changed to $db_port. Only the [server] port should become 9090: limit the substitution with a range address."
    [ "$server_port" = 9090 ] || fail "The [server] port is \"$server_port\", not 9090."
    fail "app.conf differs from what's expected in some other way. Use Reset Lesson and make exactly the three edits."
fi
[ -f "$bak" ] || fail "app.conf is right, but there's no app.conf.bak. Use sed's -i.bak so it keeps a backup of the original."
cmp -s "$bak" "$orig" || fail "app.conf is right, but app.conf.bak isn't the original file. Running sed -i.bak a second time overwrites the backup with the edited version."
pass "app.conf is fixed and app.conf.bak holds the original. The range address kept the database port safe."
