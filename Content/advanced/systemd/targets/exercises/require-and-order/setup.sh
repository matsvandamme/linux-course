set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace targets
# Two independent services: a stand-in database and an app that needs it.
changed=no
for name in db app; do
    file=/etc/systemd/system/sd-$name.service
    [ -f "$file" ] && continue
    cat > "$file" <<UNIT
[Unit]
Description=Linux Course demo $name

[Service]
Type=exec
ExecStart=/usr/bin/sleep infinity
UNIT
    changed=yes
done
[ "$changed" = yes ] && systemctl daemon-reload
exit 0
