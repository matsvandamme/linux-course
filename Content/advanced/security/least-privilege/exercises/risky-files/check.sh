set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
record=/var/lib/linuxcourse/security-least-privilege-setuid
[ -f "$record" ] || fail "The planted files aren't set up. Use Reset Lesson to create them."

for f in /usr/bin/passwd /usr/bin/sudo /usr/bin/su; do
    [ -u "$f" ] || fail "$f lost its setuid bit, and it needs it to work. Put it back with sudo chmod u+s $f."
done
left=$(find /usr/local -xdev -type f -perm /6000 2>/dev/null | head -n 1)
[ -n "$left" ] && fail "There's still a setuid or setgid program under /usr/local. find / -xdev -perm -4000 lists them."
[ -d /srv/sec-dropbox ] || fail "/srv/sec-dropbox is gone. People still need it: fix its mode instead of deleting it."
mode=$(stat -c %a /srv/sec-dropbox)
perm=$(( 8#$mode ))
if (( perm & 2 )) && ! (( perm & 8#1000 )); then
    fail "/srv/sec-dropbox is still world-writable without the sticky bit (mode $mode), so anyone can delete anyone's files there."
fi
pass "No stray setuid programs, and /srv/sec-dropbox is mode $mode. A setuid find lets anyone run commands as root through -exec."
