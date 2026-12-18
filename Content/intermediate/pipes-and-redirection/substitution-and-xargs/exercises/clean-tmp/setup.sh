set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace substitution-and-xargs
ws=$LEARNER_HOME/lessons/substitution-and-xargs

# Fixtures for the lesson's demos.
printf '%s\n' 'annual report.pdf' 'budget.ods' > "$ws/files.txt"
install -d -o learner -g learner "$ws/glob-demo" "$ws/space-demo"
touch "$ws/glob-demo/apple.txt" "$ws/glob-demo/banana.txt" "$ws/space-demo/old report.tmp"
chown learner:learner "$ws/files.txt" "$ws/glob-demo/apple.txt" "$ws/glob-demo/banana.txt" "$ws/space-demo/old report.tmp"

# cache/: .tmp files to delete, some with spaces or a quote in their names, and
# files to keep, including decoys named like the pieces of a wrongly split name.
cache=$ws/cache
install -d -o learner -g learner "$cache" "$cache/2025" "$cache/drafts"
touch "$cache/2025/old report.tmp" "$cache/drafts/draft 1.tmp" "$cache/session.tmp" "$cache/it's late.tmp" \
      "$cache/2025/old" "$cache/drafts/draft" "$cache/2025/notes.txt" "$cache/drafts/keep.md"
chown -R learner:learner "$cache"
