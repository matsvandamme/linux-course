set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace manipulating-files

p=$LEARNER_HOME/lessons/manipulating-files/project
# Keep an existing project (setup must be idempotent).
[ -d "$p" ] && exit 0

mkdir -p "$p/src" "$p/docs"
printf '# Weather station\nReads the sensors every minute.\n' > "$p/README.md"
printf '#!/bin/bash\necho "Sunny, 21 degrees"\n' > "$p/src/forecast.sh"
chmod 755 "$p/src/forecast.sh"
printf 'Install: copy src/forecast.sh somewhere in your PATH.\n' > "$p/docs/install.txt"
touch -d '2021-06-15 10:00' "$p/README.md"
touch -d '2022-02-01 16:45' "$p/src/forecast.sh"
touch -d '2021-11-30 08:15' "$p/docs/install.txt"
touch -d '2022-02-01 16:45' "$p/src" "$p/docs" "$p"
chown -R learner:learner "$p"
