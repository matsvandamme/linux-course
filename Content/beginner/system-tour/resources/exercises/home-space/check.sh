set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
file=$LEARNER_HOME/lessons/resources/home-avail.txt

[ -d "$file" ] && fail "home-avail.txt is a directory. Remove it with rmdir and write the free space into a file."
[ -f "$file" ] || fail "There's no home-avail.txt in ~/lessons/resources yet."

answer=$(awk 'NF { print; exit }' "$file" | tr -d '[:space:]')
[ -z "$answer" ] && fail "home-avail.txt is empty. Write the free space into it, the way df -h shows it."
answer=${answer%B}; answer=${answer%i}

# The real values for the filesystem holding the home directory, read at check time.
read -r size used avail pcent < <(df -h --output=size,used,avail,pcent "$LEARNER_HOME" | awk 'NR == 2')
[ "$answer" = "$avail" ] && pass "Right: $avail available on the filesystem that holds your home directory."

case $answer in
    *%) fail "$answer is the Use% column. The exercise asks how much space is still available." ;;
esac
[ "$answer" = "$size" ] && fail "$answer is the filesystem's total size. Some of it is used already: find the available column."
[ "$answer" = "$used" ] && fail "$answer is the used space. The exercise asks how much is still available."

# The amount can shift slightly as files change; accept a value within 2% of the real one.
to_bytes() { numfmt --from=iec "$1" 2>/dev/null; }
if want=$(to_bytes "$avail") && got=$(to_bytes "$answer"); then
    if awk -v w="$want" -v g="$got" 'BEGIN { d = w - g; if (d < 0) d = -d; exit !(d <= w * 0.02) }'; then
        pass "Right: about $avail available on the filesystem that holds your home directory."
    fi
    case $answer in
        *[0-9]) fail "$answer has no unit. Copy the value with its unit letter, as df -h prints it (G, M, …)." ;;
    esac
    fail "$answer doesn't match the space available on the filesystem holding ~. Run df -h ~ and read the Avail column."
fi
fail "\"$answer\" doesn't look like a size. Write it as df -h prints it, for example 12G."
