set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace awk
ws=$LEARNER_HOME/lessons/awk

# A small fixed file for the lesson's examples.
printf '%s\n' 'alice math 82' 'bob math 67' 'alice physics 91' 'carol math 74' 'bob physics 88' > "$ws/scores.txt"
chown learner:learner "$ws/scores.txt"

# The exercise input: date, time, user, file and size in bytes, separated by spaces.
store=/var/lib/linuxcourse/text-processing
orig=$store/awk-transfers.txt
install -d -m 700 "$store"
if [ ! -s "$orig" ]; then
    users=(amira bruno chen dana emil)
    files=(backup.tar report-2026.pdf photo-99812.jpg notes.txt db-dump.sql video.mp4 logs.zip)
    for i in $(seq 1 24); do
        case $(( RANDOM % 3 )) in
            0) size=$(( RANDOM % 900 + 100 )) ;;
            1) size=$(( RANDOM % 40000 + 9000 )) ;;
            2) size=$(( RANDOM * 3 + 50001 )) ;;
        esac
        printf '2026-12-%02d %02d:%02d %s %s %d\n' $(( i / 3 + 10 )) $(( RANDOM % 24 )) $(( RANDOM % 60 )) \
            "${users[RANDOM % ${#users[@]}]}" "${files[RANDOM % ${#files[@]}]}" "$size"
    done > "$orig"
    # Edge cases: exactly the limit (not larger) and one just above it.
    echo "2026-12-19 08:00 dana limit.bin 50000" >> "$orig"
    echo "2026-12-19 08:05 emil over.bin 50001" >> "$orig"
    chmod 600 "$orig"
fi
if [ ! -f "$ws/transfers.txt" ]; then
    install -m 644 -o learner -g learner "$orig" "$ws/transfers.txt"
fi
