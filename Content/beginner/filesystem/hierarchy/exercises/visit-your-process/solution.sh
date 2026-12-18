set -euo pipefail
# Simulate a terminal whose shell ran `cd /proc/$$`: inside the single quotes, $$ is that shell's own PID.
LINUXCOURSE_TERMINAL=1 setsid bash -c 'cd "/proc/$$" && while :; do sleep 60; done' </dev/null >/dev/null 2>&1 &
sleep 0.3
