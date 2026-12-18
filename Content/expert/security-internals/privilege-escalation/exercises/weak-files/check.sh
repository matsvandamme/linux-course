set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
record=/var/lib/linuxcourse/si-priv-files
[ -f "$record" ] || fail "The weak files aren't set up. Use Reset Lesson to create them."
tool=$(awk -F= '$1 == "tool" { print $2 }' "$record")
viewer=$(awk -F= '$1 == "viewer" { print $2 }' "$record")
sha=$(awk -F= '$1 == "sha" { print $2 }' "$record")

for f in /usr/bin/sudo /usr/bin/su /usr/bin/passwd /usr/bin/mount; do
    [ -u "$f" ] || fail "$f lost its setuid bit, and the system needs it. Only the files that no package owns should lose theirs."
done

if [ -e "$tool" ] && [ -u "$tool" ]; then
    fail "$tool is still setuid root. A copy of a program that can run other programs, with the setuid bit, hands out root."
fi
if [ -e "$viewer" ] && [ -g "$viewer" ]; then
    fail "$viewer is still setgid. The group is \"shadow\", which is enough to read /etc/shadow."
fi

env=/etc/profile.d/si-env.sh
[ -f "$env" ] || fail "$env is gone. Other things may rely on it: fix its permissions instead of deleting it."
[ "$(stat -c %U:%G "$env")" = "root:root" ] || fail "$env should belong to root:root."
mode=$(stat -c %a "$env")
# A group-writable file is fine when the group is root's own; anything others can write is not.
if (( 8#$mode & 8#002 )) || { (( 8#$mode & 8#020 )) && [ "$(stat -c %G "$env")" != "root" ]; }; then fail "$env is still writable by people other than root (mode $mode). Every login shell runs it, so whoever can edit it runs code as every user who logs in, root included."; fi
[ "$(sha256sum "$env" | awk '{ print $1 }')" = "$sha" ] || fail "$env's content changed. Fix the permissions, not the file."
pass "Both special bits are gone and $env is mode $mode. Package-owned setuid programs, the ones the system needs, are untouched."
