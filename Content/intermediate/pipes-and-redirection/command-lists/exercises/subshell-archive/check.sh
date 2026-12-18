set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/command-lists
archive=$ws/site.tar

[ -e "$archive" ] || fail "There's no site.tar in ~/lessons/command-lists yet."
members=$(tar -tf "$archive" 2>/dev/null) || fail "site.tar isn't a tar archive that tar can read."
# Normalise ./index.html and index.html to the same form.
names=$(printf '%s\n' "$members" | sed 's|^\./||' | awk 'NF' | sort)
if printf '%s\n' "$names" | grep -E '^(home/|site/)' >/dev/null; then
    fail "The archive stores paths like $(printf '%s\n' "$names" | awk 'NR == 1'). Run tar from inside site, so the names start at index.html."
fi
for f in index.html about.html css/style.css; do
    printf '%s\n' "$names" | grep -xF "$f" >/dev/null || fail "site.tar doesn't contain $f. Archive everything in site with tar -cf ../site.tar ."
done
[ -e "$ws/site/site.tar" ] && pass "site.tar is right, though there's an extra site.tar inside site/ you can remove."
pass "site.tar holds index.html, about.html and css/style.css with paths relative to site. With ( ), the cd happened in a child process, so your own shell stayed where it was."
