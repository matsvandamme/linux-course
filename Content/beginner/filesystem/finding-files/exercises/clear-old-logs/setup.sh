set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace finding-files

ws=$LEARNER_HOME/lessons/finding-files
logs=$ws/logs
record=/var/lib/linuxcourse/finding-files-clear-old-logs

# Keep an existing logs folder (setup must be idempotent); build a fresh one otherwise.
if [ -f "$record" ] && [ -d "$logs" ]; then
    exit 0
fi
rm -rf -- "$logs"
mkdir -p "$logs/app" "$logs/web" "$logs/db"

install -d -m 700 /var/lib/linuxcourse
: > "$record.new"
make() {  # make <path relative to logs> <age in days>
    printf 'log line\n' > "$logs/$1"
    touch -d "$2 days ago" "$logs/$1"
    printf '%s %s\n' "$(stat -c %Y "$logs/$1")" "$1" >> "$record.new"
}
n=0
for dir in app web db; do
    # Recent logs (0 to 14 days old) and old ones (45 to 400 days old), in random numbers.
    for _ in $(seq $(( RANDOM % 3 + 2 ))); do n=$(( n + 1 )); make "$dir/$dir-$n.log" $(( RANDOM % 15 )); done
    for _ in $(seq $(( RANDOM % 3 + 2 ))); do n=$(( n + 1 )); make "$dir/$dir-$n.log" $(( RANDOM % 356 + 45 )); done
done
# Old files that are not logs must survive.
make "web/archive-2023.tar.gz" 500
make "README" 300
make "db/schema.sql" 200
chown -R learner:learner "$logs"
mv "$record.new" "$record"
chmod 600 "$record"
