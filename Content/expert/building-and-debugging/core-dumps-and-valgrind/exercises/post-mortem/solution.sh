set -euo pipefail
cd /home/learner/lessons/core-dumps-and-valgrind/victim
# Produce a core file by crashing the program with core dumps enabled, then read it with gdb.
ulimit -c unlimited
rm -f core
( ./report || true ) >/dev/null 2>&1
frame=$(DEBUGINFOD_URLS= gdb -q -batch -ex 'bt 1' ./report core 2>&1 | grep -m1 '^#0 ')
fn=$(printf '%s\n' "$frame" | sed -E 's/^#0 +(0x[0-9a-f]+ in )?([A-Za-z_0-9]+) \(.*/\2/')
line=$(printf '%s\n' "$frame" | sed -E 's/.*:([0-9]+)$/\1/')
printf 'function: %s\nline: %s\n' "$fn" "$line" > postmortem.txt
