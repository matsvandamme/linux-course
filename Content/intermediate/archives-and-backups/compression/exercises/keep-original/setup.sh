set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace compression
ws=$LEARNER_HOME/lessons/compression

# Material for the lesson's examples (rewritten on every run, so always the same).
mkdir -p "$ws/demo/project/src" "$ws/demo/small"
printf '# Project\n' > "$ws/demo/project/README.md"
printf 'echo "app running"\n' > "$ws/demo/project/src/app.sh"
for i in $(seq 1 300); do
    printf 'option_%s = enabled\nowner = learner\nmode = 0644\n' "$i" > "$ws/demo/small/conf$i.ini"
done
chown -R learner:learner "$ws/demo"

# A log file big enough to be worth compressing (about 1 MB, the same every time).
if [ ! -f "$ws/server.log" ] && [ ! -f "$ws/server.log.xz" ]; then
    awk 'BEGIN { for (i = 1; i <= 20000; i++)
        printf "2026-03-%02d 12:%02d:%02d INFO GET /page/%d 200 %d ms\n", i % 28 + 1, i % 60, (i * 7) % 60, i % 97, (i * 13) % 250 }' \
        > "$ws/server.log"
    chown learner:learner "$ws/server.log"
fi
