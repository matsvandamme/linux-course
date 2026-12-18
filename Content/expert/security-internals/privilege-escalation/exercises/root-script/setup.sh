set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace privilege-escalation
record=/var/lib/linuxcourse/si-priv-job
install -d -m 700 /var/lib/linuxcourse
if [ -f "$record" ] && [ -f /opt/si-jobs/rotate.sh ]; then exit 0; fi

getent passwd si-deploy >/dev/null || useradd -M -s /bin/bash si-deploy

install -d -m 755 -o root -g root /opt/si-jobs
cat > /opt/si-jobs/rotate.sh <<'SH'
#!/bin/bash
# Rotation helper for si-app. Started as root every five minutes by /etc/cron.d/si-rotate.
source /opt/si-jobs/rotate.conf
install -d -m 755 /var/log/si-app
printf '%s keep=%s\n' "$(date +%F)" "$KEEP" > /var/log/si-app/last-rotation
SH
printf 'KEEP=7\n' > /opt/si-jobs/rotate.conf
chown root:root /opt/si-jobs/rotate.sh /opt/si-jobs/rotate.conf
chmod 755 /opt/si-jobs/rotate.sh
chmod 644 /opt/si-jobs/rotate.conf

cat > /etc/cron.d/si-rotate <<'CRON'
# Rotate the si-app log. The job runs as root.
SHELL=/bin/bash
PATH=/usr/sbin:/usr/bin:/sbin:/bin
*/5 * * * * root /opt/si-jobs/rotate.sh
CRON
chown root:root /etc/cron.d/si-rotate
chmod 644 /etc/cron.d/si-rotate

variants=(script-writable script-owner dir-writable conf-writable)
variant=${variants[$(( RANDOM % 4 ))]}
case $variant in
    script-writable) chmod 777 /opt/si-jobs/rotate.sh ;;
    script-owner)    chown si-deploy:si-deploy /opt/si-jobs/rotate.sh ;;
    dir-writable)    chmod 777 /opt/si-jobs ;;
    conf-writable)   chmod 666 /opt/si-jobs/rotate.conf ;;
esac
{
    echo "variant=$variant"
    echo "script_sha=$(sha256sum /opt/si-jobs/rotate.sh | awk '{ print $1 }')"
    echo "conf_sha=$(sha256sum /opt/si-jobs/rotate.conf | awk '{ print $1 }')"
    echo "cron_sha=$(sha256sum /etc/cron.d/si-rotate | awk '{ print $1 }')"
} > "$record"
chmod 600 "$record"
