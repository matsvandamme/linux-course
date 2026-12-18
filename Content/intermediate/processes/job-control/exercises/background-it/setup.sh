set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace job-control
ws=$LEARNER_HOME/lessons/job-control

cat > "$ws/fetcher" <<'SCRIPT'
#!/bin/bash
# Pretends to download something for ten minutes, writing its progress to fetcher.log.
log=$HOME/lessons/job-control/fetcher.log
for i in $(seq 600); do
    echo "fetched $i of 600 parts" > "$log"
    sleep 1
done
echo "finished" > "$log"
SCRIPT
chown "$LEARNER:$LEARNER" "$ws/fetcher"
chmod 755 "$ws/fetcher"
