set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/command-anatomy

[ -d "$ws/projects/2026/linux" ] && pass "projects/2026/linux exists, parents and all."
[ -e "$ws/projects/2026/linux" ] && fail "projects/2026/linux exists but isn't a directory."
[ -d "$ws/projects/2026" ] && fail "You're nearly there: projects/2026 exists, but linux inside it doesn't."
[ -d "$ws/projects" ] && fail "projects exists, but not projects/2026/linux."
[ -d "$LEARNER_HOME/projects/2026/linux" ] && fail "You created projects/2026/linux in your home directory. It belongs inside ~/lessons/command-anatomy."
fail "There's no projects/2026/linux in ~/lessons/command-anatomy yet."
