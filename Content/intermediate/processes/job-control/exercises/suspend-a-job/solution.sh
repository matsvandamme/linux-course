set -euo pipefail
# No keyboard here: simulate a terminal shell whose job ticker has been stopped (what Control-Z does).
LINUXCOURSE_TERMINAL=1 setsid bash -c '"$1" >/dev/null & sleep 0.3; kill -STOP $!; while :; do sleep 60; done' _ \
    /home/learner/lessons/job-control/ticker </dev/null >/dev/null 2>&1 &
sleep 0.5
