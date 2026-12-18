set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace editing
ws=$LEARNER_HOME/lessons/editing

if [ ! -f "$ws/deploy.conf" ]; then
    cat > "$ws/deploy.conf" <<'CONF'
# Deployment settings for the shop website
environment = staging
web_server = web01.staging.example.com
db_server = db01.staging.example.com
db_name = shop_staging
log_file = /var/log/shop/staging.log
banner = This is the staging site
CONF
    chown learner:learner "$ws/deploy.conf"
fi
