set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace first-script
ws=$LEARNER_HOME/lessons/first-script

# Example files the lesson's transcripts use. Created once; the learner may change them.
if [ ! -e "$ws/hello.sh" ]; then
    cat > "$ws/hello.sh" <<'SCRIPT'
#!/bin/bash
# hello.sh: a first script. Lines starting with # are comments.
echo "Hello from $0"
echo "Working directory: $PWD"
SCRIPT
    chown learner:learner "$ws/hello.sh"
    chmod 644 "$ws/hello.sh"
fi
if [ ! -e "$ws/show-args" ]; then
    printf '%s\n' '#!/usr/bin/printf [%s]\n' > "$ws/show-args"
    chown learner:learner "$ws/show-args"
    chmod 755 "$ws/show-args"
fi
if [ ! -e "$ws/goto-tmp.sh" ]; then
    cat > "$ws/goto-tmp.sh" <<'SCRIPT'
#!/bin/bash
# goto-tmp.sh: changes directory and sets a variable.
cd /tmp
mood=happy
echo "In the script: PWD=$PWD mood=$mood"
SCRIPT
    chown learner:learner "$ws/goto-tmp.sh"
    chmod 755 "$ws/goto-tmp.sh"
fi
