set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/analysis
log=$ws/access.log
report=$ws/top-paths.txt

[ -s "$log" ] || fail "access.log is missing or empty. Use Reset Lesson to fetch a new one from the peer."
[ -f "$report" ] || fail "There's no ~/lessons/analysis/top-paths.txt yet."

# The check's own count: field 7 of the combined format is the request path.
counts=$(awk '{ n[$7]++ } END { for (p in n) print n[p], p }' "$log" | sort -rn)
third=$(awk 'NR == 3 { print $1 }' <<<"$counts")
lines=$(awk 'NF' "$report" | wc -l)
[ "$lines" -eq 3 ] || fail "top-paths.txt has $lines non-empty lines; it needs exactly 3, one path per line."

prev=999999
seen=" "
while read -r a b rest; do
    [ -n "$a" ] || continue
    if [ -n "$b" ]; then given=$a; path=$b; else given=''; path=$a; fi
    [ -z "$rest" ] || fail "\"$a $b $rest\" has too many words. Write a count and a path, or just a path."
    real=$(awk -v p="$path" '$2 == p { print $1 }' <<<"$counts")
    [ -n "$real" ] || fail "$path doesn't appear as a path in access.log. Paths are field 7, for example /index.html."
    case $seen in *" $path "*) fail "$path is listed twice." ;; esac
    seen="$seen$path "
    if [ -n "$given" ]; then
        [[ $given =~ ^[0-9]+$ ]] || fail "\"$given $path\": the first word should be the count."
        [ "$given" -eq "$real" ] || fail "$path was requested $real times, not $given."
    fi
    [ "$real" -ge "$third" ] || fail "$path ($real requests) isn't among the three most requested paths."
    [ "$real" -le "$prev" ] || fail "The paths aren't in order: put the most requested first (sort -rn)."
    prev=$real
done < "$report"
pass "Right: those are the three most requested paths. sort | uniq -c | sort -rn is the classic way to count anything in a log."
