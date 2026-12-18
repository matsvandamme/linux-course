set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
d=/srv/acls/team

[ -d "$d" ] || fail "/srv/acls/team is missing. Use Reset Lesson to recreate it."
getent passwd alice >/dev/null || fail "The account alice is missing. Use Reset Lesson to bring her back."
if ! getfacl -cp "$d" 2>/dev/null | grep '^default:user:alice:rw' >/dev/null; then
    if getfacl -cp "$d" 2>/dev/null | grep '^user:alice:' >/dev/null; then
        fail "team has an access entry for alice, which only covers the folder itself. New files inherit the default ACL, set with setfacl -d."
    fi
    fail "team has no default ACL entry giving alice rw yet."
fi
# Create a file the way a user would, and see whether alice can write to it.
probe=$d/.linuxcourse-probe-$$
runuser -u learner -- touch "$probe" 2>/dev/null || fail "Couldn't create a test file in team as learner. Is the folder still yours?"
ok=no
runuser -u alice -- test -w "$probe" && ok=yes
rm -f "$probe"
[ $ok = yes ] && pass "New files in team now carry a user:alice entry automatically, so she can write to them."
fail "team has a default entry for alice, but she still can't write to a freshly created file. Check default:mask in getfacl's output."
