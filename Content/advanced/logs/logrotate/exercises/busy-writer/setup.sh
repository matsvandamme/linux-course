set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace logrotate
dir=$LEARNER_HOME/lessons/logrotate/worker
install -d -o learner -g learner "$dir"

# A "worker" that opens its log once, in append mode, and keeps writing through that descriptor,
# like many real programs that can't be told to reopen their log.
cat > "$dir/writer.sh" <<'SCRIPT'
#!/bin/bash
exec 3>>/home/learner/lessons/logrotate/worker/worker.log
n=0
while :; do
    n=$((n + 1))
    printf '%s worker[%s]: processed job %s\n' "$(date +%FT%T)" "$$" "$n" >&3
    sleep 0.2
done
SCRIPT
chown learner:learner "$dir/writer.sh"
chmod 755 "$dir/writer.sh"

if ! pgrep -u learner -f "$dir/writer.sh" >/dev/null; then
    runuser -u learner -- setsid bash "$dir/writer.sh" </dev/null >/dev/null 2>&1 &
    sleep 0.5
fi
