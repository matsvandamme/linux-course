set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
file=$LEARNER_HOME/lessons/overview/fstypes.txt

[ -f "$file" ] || fail "There's no fstypes.txt in ~/lessons/overview yet."
want_root=$(findmnt -n -o FSTYPE /)
want_home=$(findmnt -n -o FSTYPE -T "$LEARNER_HOME")
# Ignore blank lines and surrounding spaces.
mapfile -t lines < <(awk 'NF { gsub(/^[ \t]+|[ \t]+$/, ""); print }' "$file")

[ ${#lines[@]} -eq 0 ] && fail "fstypes.txt is empty. Put the type of / on the first line and the type of ~ on the second."
[ ${#lines[@]} -ne 2 ] && fail "fstypes.txt has ${#lines[@]} non-empty lines; it needs exactly two: the type of /, then the type of ~."
if [ "${lines[0]}" = "$want_home" ] && [ "${lines[1]}" = "$want_root" ]; then
    fail "Both types are right but in the wrong order: / comes first, then ~."
fi
[ "${lines[0]}" = "$want_root" ] || fail "The first line says \"${lines[0]}\", but that isn't the filesystem type of /. Ask findmnt about / itself."
[ "${lines[1]}" = "$want_home" ] || fail "The first line is right. The second says \"${lines[1]}\", which isn't the type of the filesystem that holds your home directory."
pass "Right: / is $want_root, the container's layered root, and ~ is $want_home on the VM's disk."
