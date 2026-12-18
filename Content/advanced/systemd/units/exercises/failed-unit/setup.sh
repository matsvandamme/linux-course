set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace units
record=/var/lib/linuxcourse/systemd-units-failed
install -d -m 700 /var/lib/linuxcourse

if [ -f "$record" ]; then
    read -r unit code < "$record"
    if [ -f "/etc/systemd/system/$unit" ]; then
        systemctl is-failed --quiet "$unit" || systemctl start "$unit" >/dev/null 2>&1 || true
        exit 0
    fi
fi

names=(report-mailer cache-warmer index-builder thumbnailer)
unit="sd-${names[$(( RANDOM % ${#names[@]} ))]}.service"
code=$(( 2 + RANDOM % 8 ))
cat > "/etc/systemd/system/$unit" <<UNIT
[Unit]
Description=Linux Course nightly job

[Service]
Type=exec
ExecStart=/bin/sh -c 'echo "cannot open /srv/course/input: No such file or directory" >&2; exit $code'

[Install]
WantedBy=multi-user.target
UNIT
systemctl daemon-reload
# Enabled, so that it fails again at every start of the lab.
systemctl enable "$unit" >/dev/null 2>&1
systemctl start "$unit" >/dev/null 2>&1 || true
printf '%s %s\n' "$unit" "$code" > "$record"
chmod 600 "$record"
# Give the process a moment to exit, so the unit is visibly failed.
for _ in 1 2 3 4 5 6 7 8 9 10; do
    systemctl is-failed --quiet "$unit" && break
    sleep 0.2
done
