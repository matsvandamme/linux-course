set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace robust-scripts
ws=$LEARNER_HOME/lessons/robust-scripts

# The fragile script the learner repairs. Created once, so a repair survives a rerun.
if [ ! -e "$ws/report.sh" ]; then
    cat > "$ws/report.sh" <<'SCRIPT'
#!/bin/bash
# report.sh DIR: count the lines of every .log file in DIR.
dir=$1
cd $dir
total=0
for f in $(ls *.log); do
    n=`wc -l < $f`
    echo "$f: $n lines"
    total=$((total + n))
done
echo "total: $total lines"
SCRIPT
    chown learner:learner "$ws/report.sh"
    chmod 755 "$ws/report.sh"
fi
mkdir -p "$ws/logs"
[ -e "$ws/logs/app.log" ] || printf '%s\n' 'started' 'ready' > "$ws/logs/app.log"
[ -e "$ws/logs/error log.log" ] || printf '%s\n' 'disk full' > "$ws/logs/error log.log"
chown -R learner:learner "$ws/logs"
