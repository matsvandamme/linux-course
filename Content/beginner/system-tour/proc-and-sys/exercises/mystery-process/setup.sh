set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace proc-and-sys

ws=$LEARNER_HOME/lessons/proc-and-sys
pidfile=$ws/mystery.pid
record=/var/lib/linuxcourse/system-tour-mystery

# Keep a running mystery process (setup must be idempotent).
if [ -f "$record" ] && [ -f "$pidfile" ]; then
    pid=$(cat "$pidfile")
    case $pid in
        ''|*[!0-9]*) ;;
        *) if { tr '\0' ' ' < "/proc/$pid/cmdline"; } 2>/dev/null | grep '^mystery ' >/dev/null; then exit 0; fi ;;
    esac
fi
pkill -u learner -f '^mystery ' || true
rm -f -- "$pidfile"

# A random directory the learner can read, recorded where only root can see it.
dir=$(find /usr/share -mindepth 1 -maxdepth 1 -type d -perm -o=rx -name '[a-z]*' | shuf -n 1)
install -d -m 700 /var/lib/linuxcourse
printf '%s\n' "$dir" > "$record"
chmod 600 "$record"

# The learner's process: it notes its PID, moves into the directory and sleeps there.
runuser -u learner -- setsid -f bash -c 'echo $$ > "$1" && cd "$2" && exec -a mystery sleep infinity' \
    _ "$pidfile" "$dir" </dev/null >/dev/null 2>&1
for _ in $(seq 1 50); do
    [ -s "$pidfile" ] && break
    sleep 0.1
done
[ -s "$pidfile" ]
