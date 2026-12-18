set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace expansion
demo=$LEARNER_HOME/lessons/expansion/demo

# Example files the lesson's transcripts use. Created once; the learner may change them.
if [ ! -d "$demo" ]; then
    install -d -o learner -g learner "$demo"
    touch "$demo/a.txt" "$demo/b.txt" "$demo/my notes.txt"
    cat > "$demo/deploy.sh" <<'SCRIPT'
#!/bin/bash
target=${1:?usage: deploy.sh TARGET}
echo "Deploying to $target"
SCRIPT
    chmod 755 "$demo/deploy.sh"
    chown learner:learner "$demo"/*
fi
