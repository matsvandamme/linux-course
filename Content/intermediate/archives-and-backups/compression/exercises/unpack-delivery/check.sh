set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/compression
u=$ws/unpacked

if [ ! -d "$u" ]; then
    [ -f "$ws/inbox/report.txt" ] && fail "The files landed in ~/lessons/compression/inbox. Unpack them into ~/lessons/compression/unpacked instead: unzip has an option for the target folder."
    [ -f "$ws/report.txt" ] && fail "The files landed in ~/lessons/compression itself. Unpack them into ~/lessons/compression/unpacked instead."
    fail "There's no ~/lessons/compression/unpacked folder yet. Find out what inbox/delivery really is first."
fi
[ -f "$u/report.txt" ] || fail "unpacked exists, but report.txt isn't directly inside it."
[ "$(cat "$u/report.txt")" = "Quarterly report: sales are up." ] || fail "unpacked/report.txt doesn't hold the delivered text."
for q in q1 q2; do
    [ -f "$u/figures/$q.csv" ] || fail "unpacked/figures/$q.csv is missing. Unpack the whole delivery."
done
pass "It was a zip archive without its extension, and now it's unpacked. file looks at the content, not the name."
