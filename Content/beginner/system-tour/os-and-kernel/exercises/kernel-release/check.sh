set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
file=$LEARNER_HOME/lessons/os-and-kernel/kernel.txt

# The real answers, asked from the running kernel and the distribution at check time.
release=$(uname -r)
version=$(. /etc/os-release && printf '%s' "${VERSION_ID:-}")
pretty=$(. /etc/os-release && printf '%s' "${PRETTY_NAME:-}")

[ -d "$file" ] && fail "kernel.txt is a directory. Remove it with rmdir and write the kernel release into a file."
[ -f "$file" ] || fail "There's no kernel.txt in ~/lessons/os-and-kernel yet."

answer=$(awk 'NF { print; exit }' "$file" | sed -e 's/^[[:space:]"'"'"']*//' -e 's/[[:space:]"'"'"']*$//')

[ -z "$answer" ] && fail "kernel.txt is empty. Write the kernel release into it."
[ "$answer" = "$release" ] && pass "Right: the kernel is $release, while the files around it are $pretty. Two different things."
case $answer in
    "$version"|"$version".*|"$pretty"|"Ubuntu $version"*)
        fail "$answer is the distribution's version. The exercise asks about the kernel: ask uname." ;;
    Linux|GNU/Linux)
        fail "$answer is the kernel's name. The exercise asks for its release; uname has an option for that." ;;
    *" $release "*|"$release "*|*" $release")
        fail "The release is in there, but so is more. Write only what uname -r prints." ;;
esac
fail "\"$answer\" doesn't match the running kernel's release. Compare it with what uname -r prints."
