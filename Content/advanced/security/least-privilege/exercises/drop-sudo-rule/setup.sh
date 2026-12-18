set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace least-privilege
for u in sec-intern sec-web; do
    getent passwd "$u" >/dev/null || useradd -m -s /bin/bash "$u"
done
if [ ! -f /etc/sudoers.d/sec-team ]; then
    cat > /etc/sudoers.d/sec-team <<'RULES'
# Temporary: sec-intern needed root for the database migration (finished in March).
sec-intern ALL=(ALL:ALL) NOPASSWD: ALL

# sec-web may test the nginx configuration, and nothing else.
sec-web ALL=(root) NOPASSWD: /usr/sbin/nginx -t
RULES
    chmod 0440 /etc/sudoers.d/sec-team
fi
visudo -cq
