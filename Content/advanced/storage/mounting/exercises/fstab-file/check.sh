set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/mounting
file=$ws/fstab

has_opt() { case ",$1," in *",$2,"*) return 0 ;; esac; return 1; }
# Converts a tmpfs size option value to bytes (k, m, g suffixes, upper or lower case).
to_bytes() {
    awk -v v="$1" 'BEGIN {
        n = v + 0; s = tolower(substr(v, length(v)))
        if (s == "k") n *= 1024; else if (s == "m") n *= 1048576; else if (s == "g") n *= 1073741824
        printf "%d\n", n }'
}

[ -f "$file" ] || fail "There's no fstab file in ~/lessons/mounting yet."
grep -v '^[[:space:]]*\(#\|$\)' "$file" >/dev/null || fail "~/lessons/mounting/fstab has no entries yet, only comments or blank lines."
if grep -E '(^|[[:space:]])~' "$file" >/dev/null; then
    fail "fstab doesn't expand ~. Write the full paths, starting with /home/learner."
fi
report=$(findmnt --verify --tab-file "$file" 2>&1)
rc=$?
if [ $rc -ne 0 ]; then
    first=$(awk '/\[E\]/ { sub(/^[ \t]+\[E\] /, ""); print; exit }' <<<"$report")
    [ -n "$first" ] || first=$(awk '/parse error at line/ { sub(/^findmnt: /, ""); print; exit }' <<<"$report")
    fail "findmnt --verify --tab-file finds problems: ${first:-exit status $rc}. Run it yourself to see them all."
fi

cache=$(findmnt --tab-file "$file" -n -r -o SOURCE,FSTYPE,OPTIONS --target "$ws/cache" 2>/dev/null | awk 'END { print }')
[ -n "$cache" ] || fail "There's no entry for $(pretty_path "$ws/cache") yet."
read -r _ ctype copts <<<"$cache"
[ "$ctype" = tmpfs ] || fail "The cache entry has type $ctype; it should be tmpfs."
size=$(awk -v RS=, -F= '$1 == "size" { print $2 }' <<<"$copts" | tr -d '\n')
[ -n "$size" ] || fail "The cache entry has no size= option."
[ "$(to_bytes "$size")" -eq 33554432 ] || fail "The cache entry's size is $size; it should be 32 MiB (size=32m)."
for o in noexec nosuid nodev; do
    has_opt "$copts" "$o" || fail "The cache entry is missing the $o option."
done

mirror=$(findmnt --tab-file "$file" -n -r -o SOURCE,FSTYPE,OPTIONS --target "$ws/mirror" 2>/dev/null | awk 'END { print }')
[ -n "$mirror" ] || fail "The cache entry is right. Now add one for $(pretty_path "$ws/mirror")."
read -r msrc mtype mopts <<<"$mirror"
has_opt "$mopts" bind || fail "The mirror entry needs the bind option."
[ "${msrc%/}" = "$ws/library" ] || fail "The mirror entry's source is $msrc; it should be the library directory, $ws/library."
[ "$mtype" = none ] || fail "For a bind mount, fstab's type field is none, not $mtype."
has_opt "$mopts" ro || fail "The mirror entry should be read-only: add ro to its options."
pass "Both entries are valid and findmnt --verify is happy. sudo mount --fstab ~/lessons/mounting/fstab -a would mount them."
