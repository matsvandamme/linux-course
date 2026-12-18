set -euo pipefail
cd /home/learner/lessons/gdb/mixer
call=$(awk '{ print $3 }' task.txt)
out=$(DEBUGINFOD_URLS= gdb -q -batch -ex 'break mix' -ex "ignore 1 $((call - 1))" -ex run -ex 'print state' -ex finish ./mixer 2>&1)
state=$(printf '%s\n' "$out" | sed -n 's/^\$1 = //p')
returns=$(printf '%s\n' "$out" | sed -n 's/^Value returned is \$2 = //p')
printf 'state: %s\nreturns: %s\n' "$state" "$returns" > answer.txt
