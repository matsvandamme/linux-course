set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace loops
demo=$LEARNER_HOME/lessons/loops/demo

# Example files the lesson's transcripts use. Created once; the learner may change them.
if [ ! -d "$demo" ]; then
    install -d -o learner -g learner "$demo"
    printf '%s\n' '  indented' 'back\slash' > "$demo/lines.txt"
    printf '%s' 'no newline at the end' >> "$demo/lines.txt"
    printf '%s\n' 'disk full' 'disk ok' > "$demo/server1.log"
    printf '%s\n' 'all quiet' > "$demo/server2.log"
    chown learner:learner "$demo"/*
fi
