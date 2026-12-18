set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/disk-usage
list=$ws/big-files.txt

[ -d "$ws/srv" ] || fail "The server tree isn't set up. Use Reset Lesson to build it."
[ -f "$list" ] || fail "There's no big-files.txt in ~/lessons/disk-usage yet."

# What the answer should be: files whose apparent size is over 1 MiB.
want=$(find "$ws/srv" -type f -size +1048576c | sort)
# What the learner wrote, normalised to absolute paths.
got=$(awk -v ws="$ws" -v home="$LEARNER_HOME" 'NF {
        gsub(/^[ \t]+|[ \t]+$/, "")
        if ($0 ~ /^~\//) $0 = home substr($0, 2)
        else if ($0 ~ /^\.\//) $0 = ws substr($0, 2)
        else if ($0 !~ /^\//) $0 = ws "/" $0
        print
    }' "$list" | sort -u)

[ -n "$got" ] || fail "big-files.txt is empty."
extra=$(comm -13 <(printf '%s\n' "$want") <(printf '%s\n' "$got"))
missing=$(comm -23 <(printf '%s\n' "$want") <(printf '%s\n' "$got"))
if [ -n "$extra" ]; then
    first=$(printf '%s\n' "$extra" | awk 'NR == 1')
    if [ "$first" = "$ws/srv/logs/old/app.log.1" ]; then
        fail "logs/old/app.log.1 is exactly 1 MiB, so it isn't larger than 1 MiB. Remove it from the list."
    fi
    fail "$(pretty_path "$first") shouldn't be on the list: it isn't a file larger than 1 MiB under srv."
fi
if [ -n "$missing" ]; then
    n=$(printf '%s\n' "$missing" | wc -l)
    fail "$n file(s) larger than 1 MiB are missing, for example $(pretty_path "$(printf '%s\n' "$missing" | awk 'NR == 1')"). Did you include the sparse one?"
fi
n=$(printf '%s\n' "$want" | wc -l)
pass "All $n files over 1 MiB, and not the one that's exactly 1 MiB. find -size compares apparent sizes, so the sparse image counts."
