set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace mkfs
img=$LEARNER_HOME/lessons/mkfs/broken.img
record=/var/lib/linuxcourse/storage-mkfs-secret

# Keep an existing image (setup must be idempotent).
if [ -f "$record" ] && [ -f "$img" ]; then
    exit 0
fi
rm -f "$img"
tmp=$(mktemp -d)
token=$(od -An -N6 -tx1 /dev/urandom | tr -d ' \n')
printf 'The vault code is %s\n' "$token" > "$tmp/secret.txt"
mkdir "$tmp/photos" "$tmp/letters"
printf 'Dear diary\n' > "$tmp/letters/2026-01-01.txt"
# 1 KiB blocks give eight block groups, so there are backup superblocks to recover from.
mkfs.ext4 -q -b 1024 -L vault -d "$tmp" "$img" 64M >/dev/null
rm -rf -- "$tmp"
# Destroy the primary superblock: 1 KiB at offset 1024.
dd if=/dev/zero of="$img" bs=1024 seek=1 count=1 conv=notrunc status=none
chown learner:learner "$img"

install -d -m 700 /var/lib/linuxcourse
printf 'The vault code is %s\n' "$token" > "$record"
chmod 600 "$record"
