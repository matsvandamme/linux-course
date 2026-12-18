set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace finding-files

ws=$LEARNER_HOME/lessons/finding-files
a=$ws/archive
record=/var/lib/linuxcourse/finding-files-the-big-one
install -d -o learner -g learner "$ws/found"

# Keep an existing archive (setup must be idempotent); build a fresh one otherwise.
if [ -f "$record" ] && [ -f "$a/$(head -n 1 "$record")" ]; then
    exit 0
fi
rm -rf -- "$a"

kinds=(scan invoice letter photo notes receipt)
exts=(pdf pdf txt jpg txt pdf)
mapfile -t nums < <(shuf -i 1000-9999 -n 40)
paths=()
i=0
for year in 2021 2022 2023 2024; do
    for month in 01 04 07 10; do
        [ $(( RANDOM % 4 )) -eq 0 ] && continue
        mkdir -p "$a/$year/$month"
        for _ in 1 2; do
            k=$(( RANDOM % ${#kinds[@]} ))
            rel=$year/$month/${kinds[$k]}-${nums[$i]}.${exts[$k]}
            i=$(( i + 1 ))
            truncate -s $(( (RANDOM % 600 + 1) * 1024 )) "$a/$rel"
            paths+=("$rel")
        done
    done
done
# One of them becomes the big one: between 2 and 5 MiB of real data.
big=${paths[$(( RANDOM % ${#paths[@]} ))]}
head -c $(( (RANDOM % 4 + 2) * 1048576 )) /dev/urandom > "$a/$big"
chown -R learner:learner "$a"

install -d -m 700 /var/lib/linuxcourse
printf '%s\n%s\n' "$big" "$(stat -c %s "$a/$big")" > "$record"
chmod 600 "$record"
