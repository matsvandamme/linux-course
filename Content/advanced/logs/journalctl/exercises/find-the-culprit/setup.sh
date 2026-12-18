set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace journalctl

# Three short-lived sensor services that all log under the same identifier, "sensord".
# One of them, chosen at random, logs a crit message; the others only warn.
record=/var/lib/linuxcourse/logs-journal-culprit
install -d -m 700 /var/lib/linuxcourse
if [ ! -s "$record" ]; then
    sensors=(north south east)
    printf 'logs-sensor-%s\n' "${sensors[RANDOM % 3]}" > "$record"
    chmod 600 "$record"
fi
culprit=$(cat "$record")

for side in north south east; do
    unit=logs-sensor-$side
    if [ "$unit" = "$culprit" ]; then
        script='echo "<6>Reading 21.4 C"; echo "<2>Temperature sensor offline, readings stopped"'
    else
        script='echo "<6>Reading 21.4 C"; echo "<4>Reading took 1.8 s, longer than expected"'
    fi
    systemctl reset-failed "$unit.service" 2>/dev/null || true
    systemd-run --unit="$unit" --description="Temperature sensor $side (Logs lesson)" \
        --property=SyslogIdentifier=sensord --quiet --wait /bin/bash -c "$script" >/dev/null
done
