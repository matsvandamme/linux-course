set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace job-control
ws=$LEARNER_HOME/lessons/job-control

cat > "$ws/keeper" <<'SCRIPT'
#!/bin/bash
# A long job that must outlive the terminal: it notes the time every ten seconds, for an hour.
for i in $(seq 360); do
    date +%T > "$HOME/lessons/job-control/keeper.log"
    sleep 10
done
SCRIPT
chown "$LEARNER:$LEARNER" "$ws/keeper"
chmod 755 "$ws/keeper"
