set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace special-bits

ws=$LEARNER_HOME/lessons/special-bits
policy=$ws/policy.txt
record=/var/lib/linuxcourse/special-bits-umask

if [ -f "$record" ] && [ -f "$policy" ]; then
    exit 0
fi
masks=(027 077 007 037 033 002)
mask=${masks[$(( RANDOM % ${#masks[@]} ))]}
printf 'Team policy: everyone works with umask %s\n' "$mask" > "$policy"
chown learner:learner "$policy"
chmod 644 "$policy"

install -d -m 700 /var/lib/linuxcourse
printf '%s\n' "$mask" > "$record"
chmod 600 "$record"
