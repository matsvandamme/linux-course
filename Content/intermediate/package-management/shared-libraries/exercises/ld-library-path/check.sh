set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/shared-libraries
file=$ws/oracle.txt
record=/var/lib/linuxcourse/shared-libraries-token

[ -f "$record" ] || fail "The oracle isn't set up. Use Reset Lesson to build it."
token=$(cat "$record")
[ -e "$file" ] || fail "There's no oracle.txt in ~/lessons/shared-libraries yet."
grep -qF "$token" "$file" && pass "The dynamic linker found libpmoracle.so.1 through LD_LIBRARY_PATH, for that one command only."
grep -q 'cannot open shared object file' "$file" && fail "oracle.txt holds the loader's error. Tell the dynamic linker where the library is for this command."
[ -s "$file" ] || fail "oracle.txt is empty. The error message goes to stderr, so the program probably didn't start: point LD_LIBRARY_PATH at its lib directory."
fail "oracle.txt doesn't contain the oracle's answer. Run pm-oracle again and redirect its output."
