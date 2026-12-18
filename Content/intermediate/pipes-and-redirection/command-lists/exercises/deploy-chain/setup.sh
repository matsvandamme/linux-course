set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace command-lists
ws=$LEARNER_HOME/lessons/command-lists

# Three pretend deployment steps. Each records itself in progress.log
# (build starts a fresh log); test always fails.
cat > "$ws/build.sh" <<'SCRIPT'
#!/bin/bash
echo "build: compiling... done"
echo build > "$(dirname "$0")/progress.log"
SCRIPT
cat > "$ws/test.sh" <<'SCRIPT'
#!/bin/bash
echo "test: 41 passed, 1 FAILED" >&2
echo test >> "$(dirname "$0")/progress.log"
exit 1
SCRIPT
cat > "$ws/ship.sh" <<'SCRIPT'
#!/bin/bash
echo "ship: uploading to production... done"
echo ship >> "$(dirname "$0")/progress.log"
SCRIPT
chown learner:learner "$ws/build.sh" "$ws/test.sh" "$ws/ship.sh"
chmod 755 "$ws/build.sh" "$ws/test.sh" "$ws/ship.sh"
