set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace account-files
ws=$LEARNER_HOME/lessons/account-files
record=/var/lib/linuxcourse/account-files-uid
install -d -o learner -g learner "$ws/uid-owner"

# Keep an existing puzzle (setup must be idempotent).
if [ -f "$record" ] && getent passwd "$(cat "$record")" >/dev/null && [ -f "$ws/question.txt" ]; then
    exit 0
fi

free_uid() {
    local n
    while :; do
        n=$(( 2000 + RANDOM % 6000 ))
        if ! getent passwd "$n" >/dev/null && ! getent group "$n" >/dev/null; then
            printf '%s\n' "$n"
            return
        fi
    done
}
for u in ana ben cleo; do
    if ! getent passwd "$u" >/dev/null; then
        n=$(free_uid)
        groupadd -g "$n" "$u"
        useradd -u "$n" -g "$u" -s /bin/bash "$u"
    fi
done
names=(ana ben cleo)
target=${names[$(( RANDOM % 3 ))]}
uid=$(getent passwd "$target" | cut -d: -f3)
install -d -m 700 /var/lib/linuxcourse
printf '%s\n' "$target" > "$record"
chmod 600 "$record"
printf 'Which account has the UID %s?\n' "$uid" > "$ws/question.txt"
chown learner:learner "$ws/question.txt"
