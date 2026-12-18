set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace disk-usage
ws=$LEARNER_HOME/lessons/disk-usage
srv=$ws/srv
record=/var/lib/linuxcourse/storage-disk-usage-hog

# Keep an existing tree (setup must be idempotent); build a fresh one otherwise.
if [ -f "$record" ] && [ -d "$srv" ]; then
    exit 0
fi
rm -rf -- "$srv"

# Writes a file of $2 KiB with real (allocated) blocks.
blob() { mkdir -p "$(dirname "$1")"; head -c "$(( $2 * 1024 ))" /dev/zero > "$1"; }

blob "$srv/logs/app.log" $(( 1200 + RANDOM % 1800 ))
blob "$srv/logs/access.log" $(( 1500 + RANDOM % 1500 ))
blob "$srv/logs/error.log" $(( 100 + RANDOM % 400 ))
blob "$srv/logs/old/app.log.1" 1024
blob "$srv/logs/old/access.log.1" $(( 600 + RANDOM % 300 ))
for i in $(seq -w 1 150); do
    blob "$srv/cache/item-$i.json" 1
done
for name in logo.png team.jpg brochure.pdf; do
    blob "$srv/uploads/$name" $(( 200 + RANDOM % 700 ))
done
blob "$srv/tmp/session.lock" 0

# A sparse decoy: huge apparent size, no blocks allocated.
mkdir -p "$srv/backups"
truncate -s 2G "$srv/backups/vm-disk.img"

# The real hog: 24 MiB of allocated blocks in a random place.
dirs=(uploads/archive cache/blobs tmp/upload-7f3a logs/old)
names=(core.dump export.tar staging.bin upload.part)
hog=$srv/${dirs[$(( RANDOM % ${#dirs[@]} ))]}/${names[$(( RANDOM % ${#names[@]} ))]}
blob "$hog" $(( 24 * 1024 ))

chown -R learner:learner "$srv"
install -d -m 700 /var/lib/linuxcourse
{
    printf '%s\n' "$hog"
    find "$srv" -type f ! -path "$hog" | sort
} > "$record"
chmod 600 "$record"
