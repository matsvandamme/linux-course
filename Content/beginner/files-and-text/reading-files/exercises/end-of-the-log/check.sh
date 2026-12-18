set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/reading-files

[ -f "$ws/backup.log" ] || fail "backup.log is missing. Use Reset Lesson to bring it back."
latest=$(awk 'END { print $NF }' "$ws/backup.log")
[ -e "$ws/$latest" ] && pass "$latest is the latest run's code. tail goes straight to the end, however long the log grows."

# A code from an earlier run?
for code in $(awk '/verification code/ { print $NF }' "$ws/backup.log"); do
    if [ -e "$ws/$code" ]; then
        day=$(awk -v c="$code" '$NF == c { print $1; exit }' "$ws/backup.log")
        fail "$code is from the run on $day, not the latest one. The answer is on the very last line; rm $code and try tail again."
    fi
done
fail "There's no file named after the latest verification code in ~/lessons/reading-files yet."
