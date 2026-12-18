set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/tar
a=$ws/site.tar

if [ ! -f "$a" ]; then
    [ -f "$ws/site/site.tar" ] && fail "site.tar is inside the site folder. Create it as ~/lessons/tar/site.tar instead."
    fail "There's no ~/lessons/tar/site.tar yet."
fi
list=$(tar -tf "$a" 2>/dev/null) || fail "tar can't read site.tar. Create it again with tar -cf."
[ -n "$list" ] || fail "site.tar is empty."

files=$(grep -v '/$' <<<"$list" | sort)
first=$(head -n 1 <<<"$list")
case $first in
    home/*) fail "The members are stored as $first: the whole path from your home directory. Run tar from ~/lessons/tar, or use -C ~/lessons/tar, so they start with site/." ;;
    ./*) fail "The members start with ./ instead of site/, so you archived the folder's contents rather than the folder. Name the folder site itself." ;;
esac
odd=$(grep -v -m1 '^site/' <<<"$list")
[ -n "$odd" ] && fail "$odd doesn't start with site/. Every member should live under site/."
log=$(grep -m1 '\.log$' <<<"$files")
[ -n "$log" ] && fail "$log is still in the archive. Exclude every file ending in .log, and remember that --exclude goes before the folder name."
cache=$(grep -m1 '^site/cache' <<<"$list")
[ -n "$cache" ] && fail "$cache is still in the archive. Exclude the site/cache folder too, written without a trailing slash."

expected=$(printf '%s\n' site/about.html site/css/style.css site/img/logo.svg site/index.html site/js/menu.js | sort)
missing=$(comm -13 <(printf '%s\n' "$files") <(printf '%s\n' "$expected") | tr '\n' ' ')
[ -n "$missing" ] && fail "Some of the site is missing from the archive: ${missing% }."
pass "site.tar holds the five site files and none of the logs or cache. Patterns without a slash, like *.log, match at any depth."
