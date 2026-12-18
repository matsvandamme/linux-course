set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
dropin=/etc/rsyslog.d/60-logs-local5.conf
dest=/var/log/logs-local5.log

[ -f "$dropin" ] || fail "There's no $dropin yet."
rsyslogd -N1 >/dev/null 2>&1 || fail "rsyslogd rejects the configuration. Run sudo rsyslogd -N1 to see which line it complains about."
pgrep -x rsyslogd >/dev/null || fail "Your rule is valid, but rsyslogd isn't running. Start it with sudo rsyslogd."

# Send one test message per case, each with a unique marker, and see where they land.
id=$(date +%s%N)
logger -t logs-check -p local5.warning "check $id warning"
logger -t logs-check -p local5.err "check $id err"
logger -t logs-check -p local5.notice "check $id notice"
logger -t logs-check -p local4.warning "check $id local4"
found() { [ -f "$dest" ] && grep -F "check $id $1" "$dest" >/dev/null; }
for _ in $(seq 30); do found err && found warning && break; sleep 0.1; done
sleep 0.2

if ! found warning && ! found err; then
    [ -f "$dest" ] || fail "A local5.warning test message didn't create $dest. If you've just written the rule, restart rsyslogd: it reads its configuration only at start-up."
    fail "A local5.warning test message didn't reach $dest. Check the selector and the path, then restart rsyslogd."
fi
found warning || fail "local5.err reached $dest, but local5.warning didn't. \"warning\" should include warning itself."
found err || fail "local5.warning reached $dest, but local5.err didn't. A plain local5.warning selector also matches every more severe level."
found notice && fail "local5.notice also landed in $dest. Only warning and more severe should go there."
found local4 && fail "A local4.warning message landed in $dest too. Only facility local5 belongs there."
pass "local5 warnings and worse go to $dest, and less severe messages stay out. Remember: rsyslogd only reads its configuration at start-up."
