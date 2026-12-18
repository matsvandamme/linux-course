set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/pipes
script=$ws/report.sh

[ -f "$script" ] || fail "report.sh is missing. Use Reset Lesson to bring it back."
grep -E 'grep .*\|' "$script" >/dev/null || fail "report.sh no longer contains its grep | sort | uniq pipeline. Keep the pipeline and change how its status is reported."

[ -x "$script" ] || fail "report.sh is no longer executable. Run chmod +x report.sh, then check again."

# Run the learner's script as the learner, from a neutral directory.
run() { (cd /tmp && runuser -u "$LEARNER" -- timeout 5 "$script" "$@" ) >/dev/null 2>&1; echo $?; }

missing=$(run "$ws/no-such-file.log")
[ "$missing" -eq 0 ] && fail "report.sh still exits 0 when the log file doesn't exist: grep fails, but the pipeline reports the status of the last sort."
ok=$(run "$ws/app.log")
[ "$ok" -eq 0 ] || fail "report.sh now fails even on app.log, which exists (exit status $ok). Only a real failure should be non-zero."
expected=$'      2 ERROR disk full\n      1 ERROR timeout'
output=$(cd /tmp && runuser -u "$LEARNER" -- timeout 5 "$script" "$ws/app.log" 2>/dev/null)
[ "$output" = "$expected" ] || fail "report.sh exits correctly, but its report on app.log changed. Keep the pipeline as it was."
pass "report.sh now exits $missing when grep can't read the log, and 0 when all goes well. That's pipefail at work."
