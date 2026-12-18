set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/logrotate
conf=$ws/app.conf
logdir=$ws/app

[ -f "$conf" ] || fail "There's no ~/lessons/logrotate/app.conf yet."
grep -F "$logdir/" "$conf" >/dev/null || fail "app.conf doesn't name the log by its absolute path, $logdir/app.log."

# Test the configuration on a copy, so your own files stay as they are: the same rules, pointed
# at a sandbox, run as you with a state file of the check's own.
box=$(runuser -u learner -- mktemp -d /tmp/logs-logrotate-check.XXXXXX)
trap 'rm -rf "$box"' EXIT
runuser -u learner -- mkdir "$box/app"
sed "s#$logdir/#$box/app/#g" "$conf" > "$box/app.conf"
chown learner:learner "$box/app.conf"
chmod 644 "$box/app.conf"
log=$box/app/app.log

as_learner() { runuser -u learner -- "$@"; }
rotate() { as_learner logrotate -f -s "$box/state" "$box/app.conf" >/dev/null 2>&1; }
write() { as_learner bash -c 'printf "%s\n" "$1" >> "$2"' _ "$1" "$log"; }
holds() { [ -f "$1" ] && grep -Fx "$2" "$1" >/dev/null; }
gz_holds() { [ -f "$1" ] && zcat "$1" 2>/dev/null | grep -Fx "$2" >/dev/null; }

write one
as_learner chmod 644 "$log"
rotate || fail "logrotate reports an error for app.conf. Run logrotate -d -s ~/lessons/logrotate/state ~/lessons/logrotate/app.conf to see it."
[ -e "$log.1.gz" ] && fail "The newest rotated copy was compressed straight away. Keep it uncompressed until the next rotation (delaycompress)."
if ! holds "$log.1" one; then
    ls "$box/app" | grep -E '^app\.log-' >/dev/null && fail "Your rotated copies are named by date. Leave out dateext, so they're numbered app.log.1, app.log.2.gz and so on."
    [ -s "$log" ] && fail "A forced rotation left app.log as it was. Is the path in app.conf exactly $logdir/app.log?"
    fail "After a forced rotation there's no app.log.1 with the old contents: no old copy was kept. How many copies does rotate keep?"
fi
[ -f "$log" ] || fail "After rotating, there's no new, empty app.log. Ask logrotate to create one."
[ "$(stat -c %a "$log")" = 640 ] || fail "The new app.log has mode $(stat -c %a "$log"), not 640. Give create the mode."

rotate || fail "logrotate failed on the second run. Run it yourself with -d to see why."
holds "$log.1" one || fail "An empty app.log was rotated too. Skip empty logs (notifempty)."

write two; rotate; write three; rotate; write four; rotate
[ -f "$log.2" ] && fail "app.log.2 isn't compressed. Older copies should be gzip-compressed (compress)."
holds "$log.1" four || fail "After several rotations app.log.1 doesn't hold the newest lines. Look at your rules again with logrotate -d."
gz_holds "$log.2.gz" three || fail "app.log.2.gz doesn't hold the lines from the rotation before. Check compress and delaycompress."
gz_holds "$log.3.gz" two || fail "app.log.3.gz is missing: logrotate should keep 3 rotated copies (rotate 3)."
[ -e "$log.4.gz" ] && fail "There's an app.log.4.gz: you keep more than 3 rotated copies. Use rotate 3."

rm -f "$log"
rotate || fail "With app.log missing, logrotate reports an error. Tell it that a missing log is fine (missingok)."
pass "app.conf rotates correctly: app.log.1 stays readable, older copies are compressed, empty logs are skipped and only 3 copies are kept."
