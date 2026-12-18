set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/integrity
manifest=$ws/site.sha256
[ -d "$ws/site" ] || fail "The site folder is missing. Use Reset Lesson to recreate it."
[ -f "$manifest" ] || fail "There's no ~/lessons/integrity/site.sha256 yet."
[ -s "$manifest" ] || fail "site.sha256 is empty."
if ! (cd "$ws" && runuser -u learner -- sha256sum -c --quiet --strict site.sha256 >/dev/null 2>&1); then
    fail "sha256sum -c site.sha256, run in ~/lessons/integrity, doesn't pass. Are the paths relative to that folder (site/...)?"
fi
missing=0
while IFS= read -r f; do
    awk -v f="$f" '{ p = $2; sub(/^\*/, "", p); sub(/^\.\//, "", p); if (p == f) found = 1 } END { exit !found }' "$manifest" || missing=$((missing + 1))
done < <(cd "$ws" && find site -type f | sort)
[ "$missing" -eq 0 ] || fail "site.sha256 passes, but $missing file(s) under site/ aren't listed. Include every file, in subfolders too."
pass "Every file under site/ has a recorded SHA-256, and the baseline verifies. Keep a copy somewhere an attacker can't write."
