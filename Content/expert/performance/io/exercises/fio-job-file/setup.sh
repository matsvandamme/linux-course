set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace io

ws=$LEARNER_HOME/lessons/io
brief=$ws/requirements.txt
# Keep an existing brief (setup must be idempotent).
[ -f "$brief" ] && exit 0

rws=(randread randwrite read write)
bss=(4k 8k 16k 64k)
depths=(2 4 8 16)
sizes=(8 16 32)
runtimes=(2 3 4)
rw=${rws[$(( RANDOM % 4 ))]}
bs=${bss[$(( RANDOM % 4 ))]}
depth=${depths[$(( RANDOM % 4 ))]}
size=${sizes[$(( RANDOM % 3 ))]}
runtime=${runtimes[$(( RANDOM % 3 ))]}

cat > "$brief" <<TXT
Write a fio job file named ~/lessons/io/job.fio for this workload:

  pattern        rw=$rw
  block size     bs=$bs
  queue depth    iodepth=$depth
  I/O engine     ioengine=libaio, with direct=1 (so the queue depth is real)
  file size      size=${size}m
  duration       runtime=${runtime} seconds (add time_based so it runs for that long)
  data file      a file inside ~/lessons/io (set filename=...)

The job must run successfully. Keep it small and short.
TXT
chown "$LEARNER:$LEARNER" "$brief"
