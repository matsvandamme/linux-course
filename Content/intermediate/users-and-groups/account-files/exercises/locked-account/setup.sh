set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace account-files
ws=$LEARNER_HOME/lessons/account-files
record=/var/lib/linuxcourse/account-files-locked
install -d -o learner -g learner "$ws/locked"

if [ -f "$record" ] && getent passwd erin frank gina >/dev/null; then
    exit 0
fi

names=(erin frank gina)
for u in "${names[@]}"; do
    getent passwd "$u" >/dev/null || useradd -s /bin/bash "$u"
    printf '%s:%s\n' "$u" "practice-$u-$RANDOM$RANDOM" | chpasswd 2>/dev/null
done
target=${names[$(( RANDOM % 3 ))]}
usermod -L "$target"
install -d -m 700 /var/lib/linuxcourse
printf '%s\n' "$target" > "$record"
chmod 600 "$record"
