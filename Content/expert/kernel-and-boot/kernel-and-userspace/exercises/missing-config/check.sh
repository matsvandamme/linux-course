set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/kernel-and-userspace
rec=/var/lib/linuxcourse/kb-userspace-lookup

[ -s "$rec" ] || fail "The exercise isn't set up. Use Reset Lesson to start it again."
want=$(head -n 1 "$rec")
[ -f "$ws/missing.txt" ] || fail "There's no missing.txt in ~/lessons/kernel-and-userspace yet. Run kb-lookup under strace first."

got=$(awk 'NF { print $1; exit }' "$ws/missing.txt")
[ -n "$got" ] || fail "missing.txt is empty. Write the full path of the file kb-lookup tried to open."

if [ "$got" = "$want" ]; then
    pass "Yes: kb-lookup asked the kernel for $want with openat() and got ENOENT, then fell back to its defaults."
fi
if [ "${got##*/}" = "${want##*/}" ]; then
    fail "That's the right file name, but give the full path, as it appears in the openat line."
fi
case $got in
    /etc/kb-*.conf) fail "That's a file in /etc, but not the one this copy of kb-lookup asks for. Read the openat line again, digit by digit." ;;
esac
fail "That doesn't look like the file kb-lookup opens. Run strace -e trace=openat on it and look for the call that ends in ENOENT."
