set -euo pipefail
# Simulate a terminal shell with fetcher as a running background job (what Control-Z then bg leaves).
LINUXCOURSE_TERMINAL=1 setsid bash -c '"$1" & while :; do sleep 60; done' _ \
    /home/learner/lessons/job-control/fetcher </dev/null >/dev/null 2>&1 &
sleep 0.5
