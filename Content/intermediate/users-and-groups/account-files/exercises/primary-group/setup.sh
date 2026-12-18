set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace account-files
ws=$LEARNER_HOME/lessons/account-files
record=/var/lib/linuxcourse/account-files-group
install -d -o learner -g learner "$ws/primary-group"

if [ -f "$record" ] && getent passwd dana >/dev/null && getent group "$(cat "$record")" >/dev/null; then
    exit 0
fi

groups=(ops finance design support)
target=${groups[$(( RANDOM % 4 ))]}
while :; do
    gid=$(( 2000 + RANDOM % 6000 ))
    getent group "$gid" >/dev/null || break
done
getent group "$target" >/dev/null || groupadd -g "$gid" "$target"
if getent passwd dana >/dev/null; then
    usermod -g "$target" dana
else
    useradd -N -g "$target" -s /bin/bash dana
fi
install -d -m 700 /var/lib/linuxcourse
printf '%s\n' "$target" > "$record"
chmod 600 "$record"
