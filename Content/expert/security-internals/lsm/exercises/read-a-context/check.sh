set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
f=$LEARNER_HOME/lessons/lsm/answers.txt
record=/var/lib/linuxcourse/si-lsm-context
[ -f "$record" ] || fail "The contexts aren't set up. Use Reset Lesson to create them."
[ -f "$f" ] || fail "~/lessons/lsm/answers.txt doesn't exist yet."
for key in user role type level file-type; do
    want=$(awk -F= -v k="$key" '$1 == k { print substr($0, length(k) + 2) }' "$record")
    got=$(awk -F= -v k="$key" '{ gsub(/[ \t\r]/, "") } $1 == k { print substr($0, length(k) + 2) }' "$f" | head -n 1)
    [ -n "$got" ] || fail "answers.txt has no line \"$key=...\"."
    [ "$got" = "$want" ] || fail "The $key isn't right. Split the security context at the colons (user:role:type:level), and take the file's type from the ls -Z line."
done
pass "All five fields right. The type (httpd_t, sshd_t...) is the part type enforcement rules talk about; the user and role are SELinux's, not your Linux login."
