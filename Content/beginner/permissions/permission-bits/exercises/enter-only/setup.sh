set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace permission-bits

ws=$LEARNER_HOME/lessons/permission-bits
vault=$ws/vault
record=/var/lib/linuxcourse/permission-bits-vault

if [ -f "$record" ] && [ -f "$vault/note.txt" ]; then
    exit 0
fi
words=(anchor beacon canyon dynamo eclipse fjord glacier horizon island jigsaw lantern meadow nebula orchid prism quiver ripple summit tundra violet)
word="${words[$(( RANDOM % ${#words[@]} ))]}$(( 10 + RANDOM % 90 ))"

rm -rf -- "$vault"
install -d -o root -g root -m 755 "$vault"
printf 'The password is: %s\n' "$word" > "$vault/note.txt"
# Decoys, so that guessing names doesn't help and listing would be useful.
for n in 1 2 3; do echo "Not this one." > "$vault/decoy-$RANDOM.txt"; done
chmod 644 "$vault"/*
chmod 711 "$vault"

install -d -m 700 /var/lib/linuxcourse
printf '%s\n' "$word" > "$record"
chmod 600 "$record"
