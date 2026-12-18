set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace chown-and-sudo

dir=$LEARNER_HOME/lessons/chown-and-sudo/config
[ -d "$dir" ] && exit 0   # keep the learner's work if setup runs again
install -d -o learner -g learner "$dir"
printf 'listen = 8080\nlog_level = info\n' > "$dir/app.conf"
printf 'not-a-real-key-%s\n' "$RANDOM" > "$dir/app.key"
chown learner:learner "$dir/app.conf" "$dir/app.key"
chmod 644 "$dir/app.conf"
chmod 600 "$dir/app.key"
