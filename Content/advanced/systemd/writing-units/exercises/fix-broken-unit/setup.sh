set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace writing-units
file=/etc/systemd/system/sd-clock.service
if [ ! -f "$file" ]; then
    cat > "$file" <<'UNIT'
[Unit]
Description=Linux Course clock

[Service]
Type=simpel
ExecStart=/usr/bin/slep infinity
Restart=sometimes

[Install]
WantedBy=multi-user.target
UNIT
    systemctl daemon-reload
fi
