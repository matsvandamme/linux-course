set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace ip-addressing

ws=$LEARNER_HOME/lessons/ip-addressing
dir=/var/lib/linuxcourse/networking-fundamentals
record=$dir/ip-addressing-ipv6

# Keep the current address (setup must be idempotent); draw a new one otherwise.
if [ -f "$record" ] && [ -f "$ws/ipv6.txt" ] && cmp -s "$record" "$ws/ipv6.txt"; then
    exit 0
fi

# Eight groups written in full: a documentation or unique-local prefix, small values with
# leading zeros, single zero groups and one or two longer runs of zeros.
groups=()
if (( RANDOM % 2 )); then
    groups+=(2001 0db8)
else
    groups+=("$(printf 'fd%02x' $(( RANDOM % 256 )))" "$(printf '%04x' $(( RANDOM % 4096 )))")
fi
for _ in 2 3 4 5 6 7; do
    case $(( RANDOM % 3 )) in
        0) groups+=(0000) ;;
        1) groups+=("$(printf '%04x' $(( RANDOM % 256 )))") ;;
        2) groups+=("$(printf '%04x' $(( 1 + RANDOM % 4095 )))") ;;
    esac
done
# Force a run of 2 or 3 zero groups somewhere in groups 2-7.
len=$(( 2 + RANDOM % 2 ))
start=$(( 2 + RANDOM % (6 - len) ))
for (( i = start; i < start + len; i++ )); do groups[i]=0000; done
# The last group is never zero, so the address ends in a visible host part.
[ "${groups[7]}" = 0000 ] && groups[7]=$(printf '%04x' $(( 1 + RANDOM % 255 )))

full=$(IFS=:; echo "${groups[*]}")
install -d -m 700 "$dir"
printf '%s\n' "$full" > "$record"
chmod 600 "$record"
cp "$record" "$ws/ipv6.txt"
chown learner:learner "$ws/ipv6.txt"
chmod 644 "$ws/ipv6.txt"
rm -f "$ws/short.txt"
