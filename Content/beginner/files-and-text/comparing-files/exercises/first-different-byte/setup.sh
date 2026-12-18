set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace comparing-files
ws=$LEARNER_HOME/lessons/comparing-files

# Fixed demo files for the lesson's verified transcripts, with fixed timestamps
# so that the headers of diff -u never change.
if [ ! -f "$ws/app.conf.orig" ]; then
    printf '%s\n' '# App settings' 'name = shop' 'port = 8080' 'workers = 2' 'log_level = info' 'cache = off' > "$ws/app.conf.orig"
    printf '%s\n' '# App settings' 'name = shop' 'port = 8443' 'workers = 4' 'log_level = info' 'cache = on' 'timeout = 30' > "$ws/app.conf"
    touch -d '2026-06-01 10:00:00 UTC' "$ws/app.conf.orig"
    touch -d '2026-06-01 11:30:00 UTC' "$ws/app.conf"
fi
if [ ! -f "$ws/app.patch" ]; then
    (cd "$ws" && diff -u app.conf.orig app.conf > app.patch) || true
fi
if [ ! -f "$ws/logo-v1.bin" ]; then
    printf 'PNG\x00\x01\x02\x03header\nimage-data-0001\n' > "$ws/logo-v1.bin"
    printf 'PNG\x00\x01\x02\x03header\nimage-data-0002\n' > "$ws/logo-v2.bin"
fi

# The exercise: two 4 KiB firmware images that differ from a random offset on.
if [ ! -f "$ws/firmware-a.bin" ]; then
    head -c 4096 /dev/urandom > "$ws/firmware-a.bin"
    cp "$ws/firmware-a.bin" "$ws/firmware-b.bin"
    first=$(shuf -i 600-3500 -n 1)
    # Overwrite a few bytes, starting at byte number $first (cmp counts from 1).
    for offset in $first $(( first + 37 )) $(( first + 301 )); do
        orig=$(od -An -tu1 -j $(( offset - 1 )) -N 1 "$ws/firmware-a.bin" | tr -d ' ')
        printf "\\$(printf '%03o' $(( (orig + 1) % 256 )))" |
            dd of="$ws/firmware-b.bin" bs=1 seek=$(( offset - 1 )) conv=notrunc status=none
    done
fi
chown -R learner:learner "$ws"
