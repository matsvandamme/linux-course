set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace loops
f=$LEARNER_HOME/lessons/loops/total.sh

# The broken script the learner repairs. Created once, so a repair survives a rerun.
if [ ! -e "$f" ]; then
    cat > "$f" <<'SCRIPT'
#!/bin/bash
# total.sh FILE: add up the whole numbers in FILE, one per line.
# Bug: it always prints total=0. Can you see why?
total=0
cat "$1" | while read -r n; do
    total=$(( total + n ))
done
echo "total=$total"
SCRIPT
    chown learner:learner "$f"
    chmod 755 "$f"
fi
