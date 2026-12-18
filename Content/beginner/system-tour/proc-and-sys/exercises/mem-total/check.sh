set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
file=$LEARNER_HOME/lessons/proc-and-sys/memtotal.txt

[ -d "$file" ] && fail "memtotal.txt is a directory. Remove it with rmdir and write the number into a file."
[ -f "$file" ] || fail "There's no memtotal.txt in ~/lessons/proc-and-sys yet."

answer=$(awk 'NF { print; exit }' "$file" | tr -d '[:space:]')
case $answer in
    MemTotal:*) fail "Nearly: write only the number, without the MemTotal: label." ;;
esac
number=${answer%kB}; number=${number%KB}; number=${number%kb}
[ -z "$answer" ] && fail "memtotal.txt is empty. Write the MemTotal number into it."
case $number in
    ''|*[!0-9]*) fail "\"$answer\" isn't a plain number. Write the MemTotal value in kB, digits only." ;;
esac

# The real value, read from the kernel at check time.
total=$(awk '$1 == "MemTotal:" { print $2 }' /proc/meminfo)
[ "$number" -eq "$total" ] && pass "Right: $total kB, read straight from the kernel. free -h shows the same total in GiB."
[ "$number" -eq $(( total / 1024 )) ] && fail "That's MemTotal in MiB. Write it in kB, exactly as /proc/meminfo shows it."
fail "$number isn't the MemTotal line's value. MemFree and MemAvailable change all the time; MemTotal doesn't."
