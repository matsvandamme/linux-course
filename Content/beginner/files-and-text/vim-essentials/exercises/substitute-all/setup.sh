set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace vim-essentials
ws=$LEARNER_HOME/lessons/vim-essentials

if [ ! -f "$ws/database.conf" ]; then
    cat > "$ws/database.conf" <<'CONF'
# Database settings for the shop
db_host = 10.0.0.5
db_name = shopdb_old
db_user = shop
backup_command = pg_dump shopdb_old > /backups/shopdb_old.sql
restore_hint = psql shopdb_old < /backups/shopdb_old.sql
CONF
    chown learner:learner "$ws/database.conf"
fi
