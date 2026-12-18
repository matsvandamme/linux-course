set -euo pipefail
ws=/home/learner/lessons/perf-and-ebpf
gcc -o "$ws/probe" "$ws/probe.c"
"$ws/probe" | awk '$1 == "run:" { print "run: " $2 } $2 == "blocked" { print $1 }' > "$ws/blocked.txt"
