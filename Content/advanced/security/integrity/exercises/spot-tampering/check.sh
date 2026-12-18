set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/integrity
rel=$ws/release
q=$ws/quarantine
record=/var/lib/linuxcourse/security-integrity-tamper
[ -f "$record" ] && [ -f "$rel/SHA256SUMS" ] || fail "The release isn't set up. Use Reset Lesson to recreate it."
read -r changed extra < "$record"
name_c=$(basename "$changed"); name_e=$(basename "$extra")

[ -e "$rel/$changed" ] && [ -e "$rel/$extra" ] && fail "Both suspicious files are still in release/. Start with sha256sum -c SHA256SUMS inside release/."
[ -e "$rel/$changed" ] && fail "One suspicious file is still in release/: one whose content no longer matches its checksum."
[ -e "$rel/$extra" ] && fail "One suspicious file is still in release/: one the manifest doesn't list at all. sha256sum -c can't see those; compare the file list with the manifest (ls -a shows hidden files)."
[ -e "$q/$name_c" ] && [ -e "$q/$name_e" ] || fail "The suspicious files left release/, but they aren't both in ~/lessons/integrity/quarantine. Move them there rather than deleting them: they're evidence."
others=$(find "$q" -mindepth 1 -maxdepth 1 ! -name "$name_c" ! -name "$name_e" -printf '%f ' 2>/dev/null)
[ -n "$others" ] && fail "quarantine/ also holds $others, which matched the manifest. Move it back to release/."
gone=$(cd "$rel" && awk '{ print $2 }' SHA256SUMS | while IFS= read -r f; do [ "$f" = "$changed" ] || [ -e "$f" ] || printf '%s ' "$f"; done)
[ -n "$gone" ] && fail "These files matched the manifest but are no longer in release/: $gone. Move them back."
if ! (cd "$rel" && sha256sum -c --quiet --ignore-missing SHA256SUMS >/dev/null 2>&1); then
    fail "release/ still has a file whose checksum doesn't match SHA256SUMS."
fi
pass "$changed had changed, and $extra wasn't in the manifest at all. A manifest only vouches for the files it lists."
