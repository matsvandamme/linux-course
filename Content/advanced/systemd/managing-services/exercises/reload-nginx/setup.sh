set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace managing-services
record=/var/lib/linuxcourse/systemd-nginx-pid
conf=/etc/nginx/conf.d/sd-status.conf
install -d -m 700 /var/lib/linuxcourse

# Start nginx without the new site, remember its main PID, then drop the site in place.
rm -f "$conf"
systemctl unmask nginx.service >/dev/null 2>&1 || true
if systemctl is-active --quiet nginx; then
    systemctl restart nginx
else
    systemctl start nginx
fi
systemctl show -P MainPID nginx > "$record"
chmod 600 "$record"
cat > "$conf" <<'CONF'
# A tiny status site on port 8080, added by the Linux Course.
server {
    listen 8080;
    location / {
        default_type text/plain;
        return 200 "status: ok\n";
    }
}
CONF
