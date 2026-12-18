set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace units
record=/var/lib/linuxcourse/systemd-units-mystery
install -d -m 700 /var/lib/linuxcourse

# Keep an existing, running mystery service (setup must be idempotent).
if [ -f "$record" ] && systemctl is-active --quiet "$(cat "$record")"; then
    exit 0
fi

# A copy of sleep with its own name, so the process is easy to spot and the unit isn't.
install -m 755 /usr/bin/sleep /usr/local/bin/sd-whisper
names=(otter badger heron lynx marten puffin)
unit="sd-${names[$(( RANDOM % ${#names[@]} ))]}.service"
cat > "/etc/systemd/system/$unit" <<UNIT
[Unit]
Description=Linux Course background helper

[Service]
ExecStart=/usr/local/bin/sd-whisper infinity

[Install]
WantedBy=multi-user.target
UNIT
systemctl daemon-reload
systemctl enable --now "$unit" >/dev/null 2>&1
printf '%s\n' "$unit" > "$record"
chmod 600 "$record"
