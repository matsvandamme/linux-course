set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
sources=/etc/apt/sources.list.d/pm-repo.sources
key=/etc/apt/keyrings/pm-archive-keyring.gpg

[ -f /srv/pm-repo/InRelease ] || fail "The course repository is missing. Use Reset Lesson to rebuild it."
[ -f "$key" ] || fail "There's no key at $key yet. Copy the repository's keyring there first."
cmp -s "$key" /srv/pm-repo/pm-archive-keyring.gpg || fail "$key isn't the course repository's key. Copy /srv/pm-repo/pm-archive-keyring.gpg again."
[ -f "$sources" ] || fail "There's no $sources yet."
if grep -qi '^Trusted:[[:space:]]*yes' "$sources"; then
    fail "Trusted: yes switches signature checking off. Remove that line and use Signed-By with the key instead."
fi
grep -qi "^Signed-By:[[:space:]]*$key[[:space:]]*\$" "$sources" || fail "$sources has no Signed-By line pointing at $key."

policy=$(apt-cache policy pm-motd 2>/dev/null)
case $(dpkg-query -W -f='${db:Status-Abbrev}' pm-motd 2>/dev/null) in
    ii*) ;;
    *)
        case "$policy" in
            *file:/srv/pm-repo*) fail "apt can see pm-motd in your repository now. Install it." ;;
        esac
        fail "The source file looks good, but apt doesn't know pm-motd yet. Did you refresh the index with sudo apt update?"
        ;;
esac
case "$policy" in
    *file:/srv/pm-repo*) ;;
    *) fail "pm-motd is installed, but not from your repository. Check $sources and refresh the index." ;;
esac
pass "apt verified the repository's signature with your key and installed pm-motd from it. Try running pm-motd."
