set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace extended-regex
ws=$LEARNER_HOME/lessons/extended-regex

# The exercise input: an application log. Some messages mention ERROR or WARN without
# being at that level, so only the level field may decide.
store=/var/lib/linuxcourse/text-processing
orig=$store/extended-regex-app.log
install -d -m 700 "$store"
if [ ! -s "$orig" ]; then
    info=('cache warmed' 'user login ok' 'retrying after ERROR from upstream' 'job finished'
          'report sent' 'WARN level threshold changed to 80' 'connection pool resized')
    debug=('query took 12ms' 'parsed 3 headers' 'ERROR counter reset to 0' 'token refreshed')
    warn=('disk 85% full' 'slow response from db' 'certificate expires in 20 days' 'retry 2 of 5')
    error=('cannot open /var/data/q.db' 'upstream timed out' 'payment service returned 502' 'out of memory in worker 3')
    for i in $(seq 1 20); do
        ts=$(printf '2026-12-18T11:%02d:%02d' $(( i * 2 )) $(( RANDOM % 60 )))
        case $(( RANDOM % 8 )) in
            0|1|2) echo "$ts INFO ${info[RANDOM % ${#info[@]}]}" ;;
            3|4) echo "$ts DEBUG ${debug[RANDOM % ${#debug[@]}]}" ;;
            5|6) echo "$ts WARN ${warn[RANDOM % ${#warn[@]}]}" ;;
            7) echo "$ts ERROR ${error[RANDOM % ${#error[@]}]}" ;;
        esac
    done > "$orig"
    # Always include the traps and at least one of each wanted level.
    {
        echo "2026-12-18T11:50:00 INFO retrying after ERROR from upstream"
        echo "2026-12-18T11:51:00 ERROR ${error[RANDOM % ${#error[@]}]}"
        echo "2026-12-18T11:52:00 DEBUG WARN level threshold changed to 80"
        echo "2026-12-18T11:53:00 WARN ${warn[RANDOM % ${#warn[@]}]}"
    } >> "$orig"
    chmod 600 "$orig"
fi
if [ ! -f "$ws/app.log" ]; then
    install -m 644 -o learner -g learner "$orig" "$ws/app.log"
fi
