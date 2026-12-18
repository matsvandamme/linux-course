set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace compression
p=$LEARNER_HOME/lessons/compression/photos

mkdir -p "$p/2025" "$p/2026"
printf 'JPEG placeholder: beach\n' > "$p/2025/beach.jpg"
printf 'JPEG placeholder: mountain\n' > "$p/2025/mountain.jpg"
printf 'JPEG placeholder: city\n' > "$p/2026/city.jpg"
printf 'Holiday photos, sorted by year.\n' > "$p/index.txt"
chown -R learner:learner "$p"
