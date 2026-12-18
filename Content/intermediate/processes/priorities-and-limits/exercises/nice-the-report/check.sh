set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh

values=$(ps -u "$LEARNER" -o ni=,comm= | awk '$2 == "nightly-report" { print $1 }')
[ -n "$values" ] || fail "nightly-report isn't running. Use Reset Lesson to start it again."
for ni in $values; do
    [ "$ni" -eq 10 ] && pass "nightly-report runs at nice 10 (PR 30 in top), so it gives way to everything at the default nice 0."
done
for ni in $values; do
    if [ "$ni" -gt 10 ]; then
        fail "nightly-report is at nice $ni, nicer than asked. As an ordinary user you can't lower it back (Permission denied), so use Reset Lesson and try again."
    fi
done
fail "nightly-report still runs at nice $(echo $values | awk '{ print $1 }'). Change its niceness while it keeps running."
