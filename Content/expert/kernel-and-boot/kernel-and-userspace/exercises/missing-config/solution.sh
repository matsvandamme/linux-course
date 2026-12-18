set -euo pipefail
ws=/home/learner/lessons/kernel-and-userspace
strace -e trace=openat -o /tmp/kb-lookup-trace.txt "$ws/kb-lookup" > /dev/null
grep -o '/etc/kb-[0-9a-f]*\.conf' /tmp/kb-lookup-trace.txt | sort -u > "$ws/missing.txt"
rm -f /tmp/kb-lookup-trace.txt
