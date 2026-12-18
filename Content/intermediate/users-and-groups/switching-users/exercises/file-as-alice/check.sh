set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
f=/home/alice/from-alice.txt

if [ -f "$f" ]; then
    owner=$(stat -c %U "$f")
    [ "$owner" = alice ] && pass "from-alice.txt belongs to alice, because she created it."
    fail "/home/alice/from-alice.txt exists, but it belongs to $owner. Remove it with sudo rm, switch to alice and create it as her."
fi
if [ -e "$LEARNER_HOME/from-alice.txt" ]; then
    fail "from-alice.txt is in your own home directory, created as learner. Switch to alice first with su - alice."
fi
getent passwd alice >/dev/null || fail "The account alice is missing. Use Reset Lesson to bring her back."
fail "There's no from-alice.txt in /home/alice yet."
