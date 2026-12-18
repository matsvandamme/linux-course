set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace conditions
ws=$LEARNER_HOME/lessons/conditions

# Example scripts the lesson's transcripts use. Created once; the learner may change them.
if [ ! -e "$ws/describe.sh" ]; then
    cat > "$ws/describe.sh" <<'SCRIPT'
#!/bin/bash
# describe.sh NUMBER: if, elif and else in action.
n=${1:?usage: describe.sh NUMBER}
if [[ ! $n =~ ^-?[0-9]+$ ]]; then
    echo "$n is not a whole number" >&2
    exit 2
elif (( n < 0 )); then
    echo "$n is negative"
elif (( n % 2 == 0 )); then
    echo "$n is even"
else
    echo "$n is odd"
fi
SCRIPT
    chown learner:learner "$ws/describe.sh"
    chmod 755 "$ws/describe.sh"
fi
if [ ! -e "$ws/reply.sh" ]; then
    cat > "$ws/reply.sh" <<'SCRIPT'
#!/bin/bash
# reply.sh ANSWER: case picks the first pattern that matches.
case ${1,,} in
    y | yes) echo "agreed" ;;
    n*)      echo "refused" ;;
    *)       echo "pardon?" ;;
esac
SCRIPT
    chown learner:learner "$ws/reply.sh"
    chmod 755 "$ws/reply.sh"
fi
