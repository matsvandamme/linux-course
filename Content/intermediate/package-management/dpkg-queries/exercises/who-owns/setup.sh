set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace dpkg-queries
ws=$LEARNER_HOME/lessons/dpkg-queries
record=/var/lib/linuxcourse/dpkg-queries-file
install -d -o learner -g learner "$ws/answer"

# Keep an existing question (setup must be idempotent); pick a new one otherwise.
if [ -f "$record" ] && [ -f "$ws/question.txt" ]; then
    exit 0
fi
# Programs whose package has a different name than the program.
files=(/usr/bin/column /usr/bin/uuidgen /usr/sbin/nft /usr/bin/lsblk /usr/bin/lspci /usr/bin/lsusb
       /usr/bin/lsattr /usr/sbin/lsmod /usr/bin/xargs /usr/bin/dig /usr/bin/ping /usr/bin/crontab
       /usr/bin/pgrep /usr/bin/killall /usr/bin/host)
file=${files[$(( RANDOM % ${#files[@]} ))]}
install -d -m 700 /var/lib/linuxcourse
printf '%s\n' "$file" > "$record"
chmod 600 "$record"
printf '%s\n' "$file" > "$ws/question.txt"
chown learner:learner "$ws/question.txt"
