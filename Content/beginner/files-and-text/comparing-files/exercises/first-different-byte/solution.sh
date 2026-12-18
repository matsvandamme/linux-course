set -euo pipefail
ws=/home/learner/lessons/comparing-files
# cmp prints "... differ: byte N, line M" and exits 1 when the files differ.
out=$(cmp "$ws/firmware-a.bin" "$ws/firmware-b.bin" || true)
n=$(printf '%s\n' "$out" | sed -n 's/.*differ: byte \([0-9]*\),.*/\1/p')
[ -n "$n" ]
touch "$ws/byte-$n"
