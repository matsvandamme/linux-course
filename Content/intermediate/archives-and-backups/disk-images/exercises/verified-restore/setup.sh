set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace disk-images
r=$LEARNER_HOME/lessons/disk-images/recovery
record=/var/lib/linuxcourse/disk-images-restore.sha256

if [ ! -f "$r/SHA256SUMS" ] || [ ! -f "$record" ]; then
    rm -rf -- "$r"
    mkdir -p "$r/backups"
    tmp=$(mktemp -d)
    # A small ext4 image; its random UUID makes every copy of the exercise unique.
    truncate -s 8M "$tmp/disk.img"
    mkfs.ext4 -q -F "$tmp/disk.img"
    (cd "$tmp" && sha256sum disk.img) > "$r/SHA256SUMS"
    install -d -m 700 /var/lib/linuxcourse
    cut -d ' ' -f 1 "$r/SHA256SUMS" > "$record"
    chmod 600 "$record"

    # Monday's backup is good.
    gzip -c "$tmp/disk.img" > "$r/backups/disk-mon.img.gz"
    # Tuesday's backup is newer, but the file was cut short in storage.
    cp "$tmp/disk.img" "$tmp/tue.img"
    head -c 65536 /dev/urandom | dd of="$tmp/tue.img" bs=1K seek=2048 conv=notrunc status=none
    gzip -c "$tmp/tue.img" > "$tmp/tue.img.gz"
    head -c $(( $(stat -c %s "$tmp/tue.img.gz") / 2 )) "$tmp/tue.img.gz" > "$r/backups/disk-tue.img.gz"
    # The live image has been damaged: its first 64 KiB are garbage now.
    cp "$tmp/disk.img" "$r/disk.img"
    head -c 65536 /dev/urandom | dd of="$r/disk.img" bs=1K conv=notrunc status=none
    rm -rf -- "$tmp"
    chown -R learner:learner "$r"
fi
