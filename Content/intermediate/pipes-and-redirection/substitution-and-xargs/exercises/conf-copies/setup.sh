set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace substitution-and-xargs
ws=$LEARNER_HOME/lessons/substitution-and-xargs

# Fixtures for the lesson's demos.
printf '%s\n' 'annual report.pdf' 'budget.ods' > "$ws/files.txt"
install -d -o learner -g learner "$ws/glob-demo" "$ws/space-demo"
touch "$ws/glob-demo/apple.txt" "$ws/glob-demo/banana.txt" "$ws/space-demo/old report.tmp"
chown learner:learner "$ws/files.txt" "$ws/glob-demo/apple.txt" "$ws/glob-demo/banana.txt" "$ws/space-demo/old report.tmp"

# conf/: configuration files to copy, one with a space in its name.
conf=$ws/conf
install -d -o learner -g learner "$conf"
printf 'port = 8080\n' > "$conf/app.conf"
printf 'host = db.internal\n' > "$conf/db.conf"
printf 'root = /var/www\n' > "$conf/web server.conf"
chown learner:learner "$conf"/*.conf
