set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
file=$LEARNER_HOME/lessons/resources/cpus.txt

[ -d "$file" ] && fail "cpus.txt is a directory. Remove it with rmdir and write the number into a file."
[ -f "$file" ] || fail "There's no cpus.txt in ~/lessons/resources yet."

answer=$(awk 'NF { print; exit }' "$file" | tr -d '[:space:]')
[ -z "$answer" ] && fail "cpus.txt is empty. Write the number of CPUs into it."
case $answer in
    *[!0-9]*) fail "\"$answer\" isn't a plain number. Write only the number of CPUs." ;;
esac

# Counted as the learner sees it, at check time.
cpus=$(runuser -u learner -- nproc)
[ "$answer" -eq "$cpus" ] && pass "Right: $cpus CPUs. A load average of $cpus would keep every one of them busy."
fail "$answer isn't the number of CPUs you can use here. Ask nproc, or read CPU(s) in lscpu."
