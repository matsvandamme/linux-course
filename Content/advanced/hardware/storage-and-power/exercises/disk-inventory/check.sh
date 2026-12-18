set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
answer_file=$LEARNER_HOME/lessons/storage-and-power/disks.txt

# Whole disks are the entries of /sys/block; skip empty ones and RAM disks (block major 1).
truth=$(for d in /sys/block/*; do
    [ "$(cat "$d/size")" -gt 0 ] || continue
    [ "$(cut -d: -f1 "$d/dev")" = 1 ] && continue
    if [ "$(cat "$d/ro")" = 1 ]; then echo "${d##*/} ro"; else echo "${d##*/} rw"; fi
done | sort)

[ -f "$answer_file" ] || fail "There's no disks.txt in ~/lessons/storage-and-power yet."
answer=$(awk 'NF { print $1, $2 }' "$answer_file" | sort)
[ -n "$answer" ] || fail "disks.txt is empty. Write one line per disk, such as: vda rw"
[ "$answer" = "$truth" ] && pass "Right: $(printf '%s\n' "$truth" | wc -l | tr -d ' ') disks, and the kernel's ro flag for each. A read-only disk refuses writes before they reach the hardware."

names_truth=$(printf '%s\n' "$truth" | awk '{ print $1 }')
names_answer=$(printf '%s\n' "$answer" | awk '{ print $1 }')
for n in $names_answer; do
    case $n in
        *[0-9]) [ -e "/sys/class/block/$n/partition" ] && fail "$n is a partition, not a whole disk. lsblk -d lists only disks." ;;
    esac
    case $n in ram*) fail "$n is a RAM disk, made of memory. Leave RAM disks out, as lsblk does." ;; esac
    grep -x "$n" <<<"$names_truth" >/dev/null || fail "$n isn't a disk with a non-zero size. Check its SIZE in lsblk."
done
for n in $names_truth; do
    grep -x "$n" <<<"$names_answer" >/dev/null || fail "The disk $n is missing from disks.txt."
done
fail "All the disks are there, but at least one ro/rw flag is wrong. Look at lsblk's RO column: 1 means ro, 0 means rw."
