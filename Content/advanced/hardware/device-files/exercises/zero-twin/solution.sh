set -euo pipefail
ws=/home/learner/lessons/device-files
name=$(stat -c '%F %Hr:%Lr %n' "$ws"/mystery/* | awk '$1 == "character" && $4 == "1:5" { sub(".*/", "", $5); print $5 }')
[ -n "$name" ]
printf '%s\n' "$name" > "$ws/zero-twin"
