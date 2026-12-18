set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace job-control
ws=$LEARNER_HOME/lessons/job-control

cat > "$ws/ticker" <<'SCRIPT'
#!/bin/bash
# Prints a tick every second for ten minutes.
for i in $(seq 600); do
    echo "tick $i"
    sleep 1
done
SCRIPT
chown "$LEARNER:$LEARNER" "$ws/ticker"
chmod 755 "$ws/ticker"
