set -euo pipefail
draft=/home/learner/lessons/sudoers/webadmin
cat > "$draft" <<'RULE'
# alice may test the nginx configuration and reload it, nothing more.
Cmnd_Alias NGINX_RELOAD = /usr/sbin/nginx -t, /usr/sbin/nginx -s reload
alice ALL=(root) NGINX_RELOAD
RULE
visudo -cf "$draft"
sudo install -m 0440 -o root -g root "$draft" /etc/sudoers.d/webadmin
rm -f "$draft"
