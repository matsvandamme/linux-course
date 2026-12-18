set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace extended-regex
ws=$LEARNER_HOME/lessons/extended-regex

# Small fixed files for the lesson's examples.
printf '%s\n' cat dog catalogue hotdog bulldog > "$ws/pets.txt"
printf '%s\n' abba abab anna level noon moon > "$ws/words.txt"
printf '%s\n' 'name="web" role="proxy"' 'user=alice id=42 note="café"' > "$ws/settings.txt"
chown learner:learner "$ws"/pets.txt "$ws"/words.txt "$ws"/settings.txt

# The exercise input: a connection log with addresses, version numbers and times.
store=/var/lib/linuxcourse/text-processing
orig=$store/extended-regex-connections.log
install -d -m 700 "$store"
if [ ! -s "$orig" ]; then
    ip() {
        case $(( RANDOM % 3 )) in
            0) printf '10.%d.%d.%d' $(( RANDOM % 256 )) $(( RANDOM % 256 )) $(( RANDOM % 254 + 1 )) ;;
            1) printf '192.168.%d.%d' $(( RANDOM % 256 )) $(( RANDOM % 254 + 1 )) ;;
            2) printf '172.%d.%d.%d' $(( RANDOM % 16 + 16 )) $(( RANDOM % 256 )) $(( RANDOM % 254 + 1 )) ;;
        esac
    }
    for i in $(seq 1 18); do
        ts=$(printf '2026-12-18T09:%02d:%02d' $(( i * 3 )) $(( RANDOM % 60 )))
        case $(( RANDOM % 6 )) in
            0) echo "$ts accepted from $(ip) port $(( RANDOM % 30000 + 30000 ))" ;;
            1) echo "$ts forwarded $(ip) -> $(ip)" ;;
            2) echo "$ts client version $(( RANDOM % 4 + 1 )).$(( RANDOM % 10 )).$(( RANDOM % 10 )) connected" ;;
            3) echo "$ts health check ok, load 0.$(( RANDOM % 90 + 10 ))" ;;
            4) echo "$ts refused $(ip): too many attempts" ;;
            5) echo "$ts closed $(ip) after $(( RANDOM % 900 + 1 )).$(( RANDOM % 10 ))s" ;;
        esac
    done > "$orig"
    # Make sure there are always a few addresses, including a line with two.
    echo "2026-12-18T10:00:00 forwarded $(ip) -> $(ip)" >> "$orig"
    echo "2026-12-18T10:00:05 accepted from $(ip) port 40022" >> "$orig"
    chmod 600 "$orig"
fi
if [ ! -f "$ws/connections.log" ]; then
    install -m 644 -o learner -g learner "$orig" "$ws/connections.log"
fi
