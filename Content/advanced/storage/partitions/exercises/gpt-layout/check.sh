set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
img=$LEARNER_HOME/lessons/partitions/disk.img

[ -f "$img" ] || fail "There's no disk.img in ~/lessons/partitions. Use Reset Lesson to get a fresh one."
json=$(sfdisk -J "$img" 2>/dev/null) || fail "disk.img has no partition table yet."
label=$(jq -r '.partitiontable.label' <<<"$json")
[ "$label" = gpt ] || fail "disk.img has a $label table, not GPT. Start the script with label: gpt (or g in fdisk)."
count=$(jq '.partitiontable.partitions | length' <<<"$json")
[ "$count" -eq 3 ] || fail "disk.img has $count partition(s); it needs exactly 3."

esp=C12A7328-F81F-11D2-BA4B-00A0C93EC93B
linux=0FC63DAF-8483-4772-8E79-3D69D8477DE4
swap=0657FD6D-A4AB-43C4-84E5-0933C84B4F4F
# One tab-separated line per partition, in partition-number order.
mapfile -t parts < <(jq -r '.partitiontable.partitions
    | sort_by(.node | capture("(?<n>[0-9]+)$").n | tonumber)[]
    | [.start, .size, (.type | ascii_upcase), (.name // "")] | @tsv' <<<"$json")

check_part() {   # number, wanted type, type name, wanted size in sectors (0 = any), wanted name
    local n=$1 want_type=$2 type_name=$3 want_size=$4 want_name=$5 start size type name
    IFS=$'\t' read -r start size type name <<<"${parts[$((n - 1))]}"
    [ $(( start % 2048 )) -eq 0 ] || fail "Partition $n starts at sector $start, which isn't on a 1 MiB boundary. Let the tool choose the start."
    if [ "$type" != "$want_type" ]; then
        case $type in
            "$esp") type="EFI System" ;;
            "$linux") type="Linux filesystem" ;;
            "$swap") type="Linux swap" ;;
        esac
        fail "Partition $n has type $type; it should be $type_name."
    fi
    if [ "$want_size" -gt 0 ] && [ "$size" -ne "$want_size" ]; then
        fail "Partition $n is $(( size / 2048 )) MiB ($size sectors); it should be $(( want_size / 2048 )) MiB."
    fi
    [ "$name" = "$want_name" ] || fail "Partition $n is named \"$name\"; it should be named $want_name."
}
check_part 1 "$esp" "EFI System" 131072 esp
check_part 2 "$linux" "Linux filesystem" 262144 root
check_part 3 "$swap" "Linux swap" 0 swap
IFS=$'\t' read -r _ size3 _ _ <<<"${parts[2]}"
[ "$size3" -ge $(( 60 * 2048 )) ] || fail "Partition 3 is only $(( size3 / 2048 )) MiB; let it use the rest of the disk."
pass "A GPT disk with an ESP, a root partition and swap, all on 1 MiB boundaries."
