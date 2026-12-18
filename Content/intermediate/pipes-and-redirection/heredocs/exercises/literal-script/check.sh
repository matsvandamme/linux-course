set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/heredocs
script=$ws/greet.sh
expected='#!/bin/bash
echo "Hello, $1! Today is $(date +%A)."'

[ -e "$script" ] || fail "There's no greet.sh in ~/lessons/heredocs yet."
content=$(cat "$script")
[ "$content" = "$expected" ] && pass "greet.sh keeps \$1 and \$(date +%A) as written, so they run each time the script does. Try: bash greet.sh Sam"
if grep -F 'Hello, !' "$script" >/dev/null || grep -E 'Today is [A-Z][a-z]+day\.' "$script" >/dev/null; then
    fail "The shell expanded \$1 and \$(date +%A) while writing the file. Quote the delimiter, <<'EOF', so the here-doc is copied literally."
fi
[ "$(awk 'NR == 1' "$script")" = '#!/bin/bash' ] || fail "The first line of greet.sh should be #!/bin/bash."
fail "greet.sh should contain exactly the two lines from the exercise, with nothing else."
