set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace writing-units
vendor=/usr/lib/systemd/system/sd-greeter.service
record=/var/lib/linuxcourse/systemd-greeter.sha256
install -d -m 700 /var/lib/linuxcourse
# A unit as a package would ship it. $$ passes a literal $ to the shell.
cat > "$vendor" <<'UNIT'
[Unit]
Description=Linux Course greeter

[Service]
Environment=GREETING=Hello
ExecStart=/bin/sh -c 'while :; do echo "$$GREETING from the greeter"; sleep 30; done'
UNIT
sha256sum "$vendor" | awk '{ print $1 }' > "$record"
chmod 600 "$record"
systemctl daemon-reload
systemctl start sd-greeter.service
