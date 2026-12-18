set -euo pipefail
ws=/home/learner/lessons/container-is-a-process
allowed=$(capsh --decode="$(awk '/^CapBnd/ { print $2 }' /proc/1/status)" | cut -d= -f2 | tr ',' '\n')
: > "$ws/allowed.txt"
while read -r cap; do
    if grep -x "$cap" <<< "$allowed" >/dev/null; then echo "$cap" >> "$ws/allowed.txt"; fi
done < "$ws/caps.txt"
