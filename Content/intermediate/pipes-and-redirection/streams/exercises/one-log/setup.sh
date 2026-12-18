set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace streams
ws=$LEARNER_HOME/lessons/streams

# both.sh: the lesson's demo, one line on stderr between two on stdout.
cat > "$ws/both.sh" <<'SCRIPT'
#!/bin/bash
echo "out: line one"
echo "err: something failed" >&2
echo "out: line two"
SCRIPT

# sync.sh: the exercises' script, mixing normal output and error messages.
cat > "$ws/sync.sh" <<'SCRIPT'
#!/bin/bash
# Pretends to copy five files; two of them fail.
echo "copied notes.txt"
echo "sync.sh: cannot read photo.jpg: Permission denied" >&2
echo "copied budget.ods"
echo "sync.sh: cannot read secrets.kdbx: Permission denied" >&2
echo "copied todo.md"
echo "summary: 3 copied, 2 failed"
SCRIPT

chown learner:learner "$ws/both.sh" "$ws/sync.sh"
chmod 755 "$ws/both.sh" "$ws/sync.sh"
