set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace pipes
ws=$LEARNER_HOME/lessons/pipes

# report.sh: a pipeline whose failures go unnoticed until pipefail is set.
if [ ! -f "$ws/report.sh" ]; then
    cat > "$ws/report.sh" <<'SCRIPT'
#!/bin/bash
# Usage: report.sh LOGFILE
# Prints how often each ERROR message occurs in LOGFILE, most frequent first.
grep ERROR "$1" | sort | uniq -c | sort -rn
SCRIPT
fi
cat > "$ws/app.log" <<'DATA'
INFO started
ERROR disk full
INFO request served
ERROR timeout
ERROR disk full
INFO stopped
DATA
chown learner:learner "$ws/report.sh" "$ws/app.log"
chmod 755 "$ws/report.sh"
