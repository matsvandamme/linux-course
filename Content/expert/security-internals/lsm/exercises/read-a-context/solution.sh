set -euo pipefail
ws=/home/learner/lessons/lsm
pctx=$(awk '/^\$ ps/ { getline; print $1; exit }' "$ws/contexts.txt")
fctx=$(awk '/^\$ ls/ { getline; print $1; exit }' "$ws/contexts.txt")
IFS=: read -r u r t l <<<"$pctx"
l=${pctx#*:*:*:}
ft=$(printf '%s' "$fctx" | cut -d: -f3)
printf 'user=%s\nrole=%s\ntype=%s\nlevel=%s\nfile-type=%s\n' "$u" "$r" "$t" "$l" "$ft" > "$ws/answers.txt"
