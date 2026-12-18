set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/command-lists
progress=$ws/progress.log
log=$ws/deploy.log

[ -e "$progress" ] || fail "No step has run yet: progress.log doesn't exist. Start the list with ./build.sh."
steps=$(paste -sd' ' "$progress")
case $steps in
    "build test")
        [ -f "$log" ] && grep -x 'deploy failed' "$log" >/dev/null \
            && pass "build ran, test failed, ship was skipped, and the || branch logged it. That's && and || doing their jobs."
        fail "Good: ship was skipped after test failed. Now make the same list append the line \"deploy failed\" to deploy.log when a step fails, with ||."
        ;;
    "build test ship")
        fail "ship ran even though test failed. Join the steps with && instead of ;, then run the whole list again." ;;
    "build")
        fail "Only build.sh ran. Chain test.sh after it with &&, and ship.sh after that." ;;
    *)
        fail "progress.log shows the steps \"$steps\". Run ./build.sh, ./test.sh and ./ship.sh in that order, in one list." ;;
esac
