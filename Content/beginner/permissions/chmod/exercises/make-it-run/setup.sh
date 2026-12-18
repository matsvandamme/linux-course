set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace chmod

f=$LEARNER_HOME/lessons/chmod/hello.sh
[ -f "$f" ] && exit 0   # keep the learner's work if setup runs again
printf '#!/bin/bash\necho "Hello from a script!"\n' > "$f"
chown learner:learner "$f"
chmod 644 "$f"
