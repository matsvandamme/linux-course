set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace substitution-and-xargs
ws=$LEARNER_HOME/lessons/substitution-and-xargs

# Fixtures for the lesson's demos.
printf '%s\n' 'annual report.pdf' 'budget.ods' > "$ws/files.txt"
install -d -o learner -g learner "$ws/glob-demo" "$ws/space-demo"
touch "$ws/glob-demo/apple.txt" "$ws/glob-demo/banana.txt" "$ws/space-demo/old report.tmp"
chown learner:learner "$ws/files.txt" "$ws/glob-demo/apple.txt" "$ws/glob-demo/banana.txt" "$ws/space-demo/old report.tmp"
