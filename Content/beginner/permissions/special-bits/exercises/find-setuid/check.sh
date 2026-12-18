set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
f=$LEARNER_HOME/lessons/special-bits/setuid.txt

[ -f "$f" ] || fail "There's no setuid.txt in ~/lessons/special-bits yet."
[ -s "$f" ] || fail "setuid.txt is empty. Did the find command print anything?"

expected=$(find /usr/bin -perm -4000 | sort)
# Accept /bin/... for /usr/bin/..., surrounding spaces and blank lines.
given=$(sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//' -e 's#^/bin/#/usr/bin/#' "$f" | awk 'NF' | sort -u)

if [ "$given" = "$expected" ]; then
    pass "All $(printf '%s\n' "$expected" | wc -l) setuid programs in /usr/bin, passwd and sudo among them. These are worth knowing on any system you look after."
fi
if printf '%s\n' "$given" | grep -v '^/' >/dev/null; then
    fail "setuid.txt should hold one full path per line, such as /usr/bin/passwd, as find prints them."
fi
extra=$(comm -13 <(printf '%s\n' "$expected") <(printf '%s\n' "$given") | head -n 1)
missing=$(comm -23 <(printf '%s\n' "$expected") <(printf '%s\n' "$given") | wc -l)
[ -n "$extra" ] && fail "$extra isn't a setuid file in /usr/bin. Search with -perm -4000, which matches the setuid bit only."
fail "$missing setuid program(s) are missing from setuid.txt. Let find write the whole list, with > setuid.txt."
