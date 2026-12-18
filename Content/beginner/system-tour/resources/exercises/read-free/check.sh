set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/resources
file=$ws/available.txt
record=/var/lib/linuxcourse/system-tour-free

[ -f "$record" ] && [ -f "$ws/server-free.txt" ] || fail "The snapshot isn't set up. Use Reset Lesson to create it."
read -r available free cache total used < "$record"

[ -d "$file" ] && fail "available.txt is a directory. Remove it with rmdir and write the number into a file."
[ -f "$file" ] || fail "There's no available.txt in ~/lessons/resources yet."

answer=$(awk 'NF { print; exit }' "$file" | tr -d '[:space:]')
number=${answer%MiB}; number=${number%Mi}; number=${number%M}
[ -z "$answer" ] && fail "available.txt is empty. Write the number of MiB into it."
case $number in
    ''|*[!0-9]*) fail "\"$answer\" isn't a plain number. Write just the number of MiB, such as 1234." ;;
esac

[ "$number" -eq "$available" ] && pass "Right: about $available MiB for new programs, even though only $free MiB is completely free. The page cache gives memory back."
[ "$number" -eq "$free" ] && fail "$number MiB is the free column: memory holding nothing at all. New programs can also use memory the cache gives back."
[ "$number" -eq "$(( free + cache ))" ] && fail "Close, but free plus buff/cache overestimates: not all cached memory can be given back. The kernel's own estimate has a column of its own."
[ "$number" -eq "$cache" ] && fail "$number MiB is buff/cache. Look for the column that estimates memory for new programs."
[ "$number" -eq "$total" ] && fail "$number MiB is the total. Some of it is already in use."
[ "$number" -eq "$used" ] && fail "$number MiB is the used column, memory that's taken. The question is how much is left."
fail "$number doesn't match any column on the Mem: line. Read the snapshot again with cat."
