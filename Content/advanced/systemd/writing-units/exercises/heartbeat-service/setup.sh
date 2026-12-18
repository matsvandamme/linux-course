set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace writing-units
script=$LEARNER_HOME/lessons/writing-units/heartbeat.sh
cat > "$script" <<'SCRIPT'
#!/bin/bash
# Appends a line to heartbeat.log, in the current directory, every 5 seconds.
while true; do
    printf '%s beat from %s (PID %s)\n' "$(date +%T)" "$(id -un)" "$$" >> heartbeat.log
    sleep 5
done
SCRIPT
chown learner:learner "$script"
chmod 755 "$script"

# The sample unit the lesson text walks through.
cat > "$LEARNER_HOME/lessons/writing-units/sd-hello.service" <<'UNIT'
[Unit]
Description=A first unit

[Service]
ExecStart=/usr/bin/sleep infinity
UNIT
chown learner:learner "$LEARNER_HOME/lessons/writing-units/sd-hello.service"
