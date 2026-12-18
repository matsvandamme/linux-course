set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
f=$LEARNER_HOME/lessons/seccomp/nnp.txt
[ -u /usr/local/bin/si-idcheck ] && getent passwd si-svc >/dev/null || fail "si-idcheck isn't set up. Use Reset Lesson to create it."
[ -f "$f" ] || fail "~/lessons/seccomp/nnp.txt doesn't exist yet."
svc=$(id -u si-svc)
want_normal=$(runuser -u learner -- si-idcheck | sed 's/.*euid=//')
want_nnp=$(runuser -u learner -- setpriv --no-new-privs si-idcheck | sed 's/.*euid=//')
read -r a b extra < "$f" || true
[ -n "${a:-}" ] && [ -n "${b:-}" ] || fail "nnp.txt should contain two numbers on one line: the effective user ID of si-idcheck normally, and under no_new_privs."
[ -z "${extra:-}" ] || fail "nnp.txt should contain exactly two numbers."
[ "$a" = "$want_normal" ] || fail "The first number should be the euid that si-idcheck reports when you run it normally (the setuid program's owner)."
[ "$b" = "$want_nnp" ] || fail "The second number should be the euid it reports when started with no_new_privs set (setpriv --no-new-privs si-idcheck)."
[ "$a" != "$b" ] || fail "Those two should differ: run si-idcheck both ways."
pass "Normally si-idcheck runs as si-svc ($svc); with no_new_privs the setuid bit is ignored and it keeps your own ID ($b)."
