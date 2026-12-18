set -euo pipefail
ws=/home/learner/lessons/io
want() { awk -v k="$1" '{ for (i = 1; i <= NF; i++) if (index($i, k "=") == 1) { v = substr($i, length(k) + 2); sub(/[^a-z0-9].*/, "", v); print v; exit } }' "$ws/requirements.txt"; }
rw=$(want rw); bs=$(want bs); depth=$(want iodepth); size=$(want size); runtime=$(want runtime)
cat > "$ws/job.fio" <<JOB
[global]
ioengine=libaio
direct=1
runtime=$runtime
time_based

[lesson-job]
rw=$rw
bs=$bs
iodepth=$depth
size=$size
filename=$ws/fio-data.bin
JOB
