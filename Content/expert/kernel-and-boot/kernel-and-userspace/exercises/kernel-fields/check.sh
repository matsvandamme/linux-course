set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
file=$LEARNER_HOME/lessons/kernel-and-userspace/kernel.txt

[ -f "$file" ] || fail "There's no kernel.txt in ~/lessons/kernel-and-userspace yet."

# The truth comes from the running kernel, never from a literal.
want_release=$(uname -r)
want_machine=$(uname -m)
want_builder=$(sed -n 's/^Linux version [^ ]* (\([^)]*\)).*/\1/p' /proc/version)

get() {  # value of "key=value" (spaces around = and at the ends are ignored); last one wins
    awk -F= -v k="$1" '
        { key=$1; gsub(/^[ \t]+|[ \t]+$/, "", key) }
        key == k { v=substr($0, index($0, "=") + 1); gsub(/^[ \t]+|[ \t]+$/, "", v); found=v }
        END { print found }' "$file"
}

release=$(get release)
machine=$(get machine)
builder=$(get builder)

[ -n "$release" ] || fail "kernel.txt has no release= line. Write it as release=VALUE, one field per line."
[ -n "$machine" ] || fail "kernel.txt has no machine= line yet."
[ -n "$builder" ] || fail "kernel.txt has no builder= line yet. It's the first thing in parentheses in /proc/version."

[ "$release" = "$want_release" ] || fail "release= is \"$release\", but that isn't what uname -r reports."
[ "$machine" = "$want_machine" ] || fail "machine= is \"$machine\"; uname has an option for the CPU architecture."
if [ "$builder" != "$want_builder" ]; then
    fail "builder= is \"$builder\". Look at the first pair of parentheses after the release in /proc/version: user@host."
fi
pass "All three match: the kernel is $want_release, built by $want_builder. Programs can't see these fields without asking the kernel."
