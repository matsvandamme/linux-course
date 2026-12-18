set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
app=sd-app.service
db=sd-db.service

[ -f /etc/systemd/system/$app ] && [ -f /etc/systemd/system/$db ] || fail "The demo services are missing. Use Reset Lesson to recreate them."
for unit in $app $db; do
    [ "$(systemctl show -P NeedDaemonReload "$unit")" = no ] || fail "$unit changed on disk since systemd read it. Run sudo systemctl daemon-reload."
done
has() { systemctl show -P "$1" "$2" | tr ' ' '\n' | grep -x "$3" >/dev/null; }
has After $db $app && fail "sd-db.service is ordered after sd-app.service: that's the wrong way round. The app waits for the database."
if ! has Requires $app $db && ! has BindsTo $app $db; then
    has Wants $app $db && fail "Wants= pulls sd-db in, but it's the weak form: the app would keep running without its database. Use Requires=."
    fail "sd-app.service has no requirement dependency on sd-db.service yet. Add one in its [Unit] section."
fi
has After $app $db || fail "sd-app requires sd-db, but without After= both would start at the same moment. Order sd-app after sd-db."

# Behaviour: starting the app pulls in the database; stopping the database stops the app.
systemctl stop $app $db >/dev/null 2>&1
systemctl start $app >/dev/null 2>&1 || fail "sd-app.service failed to start. Look at systemctl status sd-app."
systemctl is-active --quiet $db || fail "Starting sd-app.service didn't start sd-db.service."
systemctl stop $db >/dev/null 2>&1
stopped=no
systemctl is-active --quiet $app || stopped=yes
systemctl start $app >/dev/null 2>&1
[ "$stopped" = yes ] || fail "Stopping sd-db left sd-app running. Requires= should take the app down with it."
pass "Starting sd-app pulls sd-db in first, and stopping sd-db stops sd-app: requirement and ordering, two separate settings."
