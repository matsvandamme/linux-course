set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
file=$LEARNER_HOME/lessons/os-and-kernel/codename.txt

# The real answer, read from this system at check time.
codename=$(. /etc/os-release && printf '%s' "${VERSION_CODENAME:-}")
version=$(. /etc/os-release && printf '%s' "${VERSION_ID:-}")
[ -n "$codename" ] || fail "This system's /etc/os-release has no VERSION_CODENAME, so there's nothing to compare with."

[ -d "$file" ] && fail "codename.txt is a directory. Remove it with rmdir and write the codename into a file."
[ -f "$file" ] || fail "There's no codename.txt in ~/lessons/os-and-kernel yet."

# First non-empty line, without surrounding spaces or quotes.
answer=$(awk 'NF { print; exit }' "$file" | sed -e 's/^[[:space:]"'"'"']*//' -e 's/[[:space:]"'"'"']*$//')
lower=$(printf '%s' "$answer" | tr '[:upper:]' '[:lower:]')

[ -z "$answer" ] && fail "codename.txt is empty. Write the codename into it, for example with echo and >."
[ "$answer" = "$codename" ] && pass "Right: this is Ubuntu $version, codename $codename. Ubuntu's package sources use that name too."
[ "$lower" = "$codename" ] && pass "Right, $codename. (VERSION_CODENAME writes it in lowercase, which is how scripts expect it.)"
case $lower in
    "VERSION_CODENAME=$codename"|"version_codename=$codename"|"ubuntu_codename=$codename")
        fail "Nearly: write only the value after the = sign, not the whole line." ;;
    "$codename "*|*" $codename"*)
        fail "Nearly: write only the one-word codename, exactly as VERSION_CODENAME shows it." ;;
esac
[ "$answer" = "$version" ] && fail "$version is the release number. The exercise asks for the codename, a word."
fail "\"$answer\" isn't this release's codename. Look for VERSION_CODENAME in /etc/os-release."
