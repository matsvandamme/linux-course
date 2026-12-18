set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace permission-bits

ws=$LEARNER_HOME/lessons/permission-bits
cat_dir=$ws/catalogue
record=/var/lib/linuxcourse/permission-bits-catalogue
install -d -o learner -g learner "$ws/found"

if [ -f "$record" ] && [ -f "$cat_dir/$(cat "$record")" ]; then
    exit 0
fi
words=(amber birch cobalt dune ember fern garnet hazel indigo juniper kestrel lagoon maple nectar onyx pebble quartz rowan saffron thistle)
name="${words[$(( RANDOM % ${#words[@]} ))]}-$(( 100 + RANDOM % 900 )).txt"

rm -rf -- "$cat_dir"
install -d -o root -g root -m 755 "$cat_dir"
echo "You found me." > "$cat_dir/$name"
chmod 644 "$cat_dir/$name"
chmod 744 "$cat_dir"

install -d -m 700 /var/lib/linuxcourse
printf '%s\n' "$name" > "$record"
chmod 600 "$record"
