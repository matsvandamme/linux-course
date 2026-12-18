set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace editing
ws=$LEARNER_HOME/lessons/editing

if [ ! -f "$ws/make-tea.txt" ]; then
    cat > "$ws/make-tea.txt" <<'STEPS'
How to make tea
1. Boil the water.
4. Wait three minutes.
2. Put a tea bag in the cup.
3. Pour the water into the cup.
5. Remove the tea bag.
STEPS
    chown learner:learner "$ws/make-tea.txt"
fi
