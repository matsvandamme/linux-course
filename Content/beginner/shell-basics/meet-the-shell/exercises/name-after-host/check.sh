set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/meet-the-shell
host=$(hostname)

if [ -e "$ws/$host" ]; then
    pass "Right: this computer is called $host."
fi
if [ -e "$ws/hostname" ]; then
    fail "You created a file called \"hostname\". Run hostname on its own first, then use the name it prints."
fi
fail "There's no file named after this computer in ~/lessons/meet-the-shell yet."
