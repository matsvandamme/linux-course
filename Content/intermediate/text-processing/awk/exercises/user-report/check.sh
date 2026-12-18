set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/awk
orig=/var/lib/linuxcourse/text-processing/awk-uploads.csv
out=$ws/report.txt

[ -f "$orig" ] || fail "The exercise isn't set up. Use Reset Lesson to create uploads.csv."
[ -f "$out" ] || fail "There's no report.txt in ~/lessons/awk yet."

# Totals computed in bash, so the check doesn't share the learner's tool.
want=$(mktemp)
trap 'rm -f "$want"' EXIT
declare -A total=()
{
    read -r _header
    while IFS=, read -r _ user _ bytes; do
        total[$user]=$(( ${total[$user]:-0} + bytes ))
    done
} < "$orig"
for u in "${!total[@]}"; do printf '%-10s %8d\n' "$u" "${total[$u]}"; done | LC_ALL=C sort > "$want"

cmp -s "$out" "$want" && pass "report.txt is right: $(wc -l < "$want") users, totals and alignment. One pass of awk, an array and printf."
[ -s "$out" ] || fail "report.txt is empty. Run your awk program without the redirection and look at what it prints."
grep -q '^user ' "$out" && fail "report.txt has a line for \"user\": that's the header line. Skip it with NR > 1."
sorted=$(mktemp); LC_ALL=C sort "$out" > "$sorted"
if cmp -s "$sorted" "$want"; then rm -f "$sorted"; fail "The totals are right, but the lines aren't sorted by user name. Pipe awk's output through sort."; fi
rm -f "$sorted"
squeezed=$(mktemp); tr -s ' ' < "$want" > "$squeezed"
if tr -s ' ' < "$out" | cmp -s - "$squeezed"; then rm -f "$squeezed"; fail "The names and totals are right, but the spacing isn't. Use printf \"%-10s %8d\\n\" for each line."; fi
rm -f "$squeezed"
fail "The totals in report.txt don't match uploads.csv. Split the fields on commas with -F, and add up the bytes column, \$4, per user."
