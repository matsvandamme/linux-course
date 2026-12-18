set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/getting-help

[ -e "$ws/section-5" ] && pass "Section 5 holds file formats and conventions, such as /etc/passwd."
for n in 1 2 3 4 6 7 8 9; do
    if [ -e "$ws/section-$n" ]; then
        fail "section-$n isn't the one. Read the list of sections in man man again, then remove section-$n with rm."
    fi
done
fail "There's no section-N file in ~/lessons/getting-help yet."
