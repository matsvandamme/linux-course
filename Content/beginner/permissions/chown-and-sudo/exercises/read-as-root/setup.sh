set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace chown-and-sudo

f=$LEARNER_HOME/lessons/chown-and-sudo/secret.txt
record=/var/lib/linuxcourse/chown-and-sudo-secret

if [ -f "$record" ] && [ -f "$f" ]; then
    exit 0
fi
code=$(( 100000 + RANDOM % 900000 ))
printf 'The code is %s\n' "$code" > "$f"
chown root:root "$f"
chmod 600 "$f"

install -d -m 700 /var/lib/linuxcourse
printf '%s\n' "$code" > "$record"
chmod 600 "$record"
