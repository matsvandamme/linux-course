set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace editing
ws=$LEARNER_HOME/lessons/editing

# Keep the learner's work if the file is already there.
if [ ! -f "$ws/shopping.txt" ]; then
    cat > "$ws/shopping.txt" <<'LIST'
Shoping list for Saturday
- bread
- milk
- tomatos
- washing-up liquid
- cofee
LIST
    chown learner:learner "$ws/shopping.txt"
fi
