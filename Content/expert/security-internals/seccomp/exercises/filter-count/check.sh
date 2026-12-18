set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
f=$LEARNER_HOME/lessons/seccomp/jailed.txt
pid=$(pgrep -x si-jailed | awk 'NR == 1')
[ -n "$pid" ] || fail "The si-jailed process isn't running any more. Use Reset Lesson to start it again."
[ -f "$f" ] || fail "~/lessons/seccomp/jailed.txt doesn't exist yet."

read -r mode filters nnp extra < <(awk '$1 == "Seccomp:" { m = $2 } $1 == "Seccomp_filters:" { f = $2 } $1 == "NoNewPrivs:" { n = $2 } END { print m, f, n }' "/proc/$pid/status")
read -r a b c extra < "$f" || true
case ${a:-}${b:-}${c:-} in
    "") fail "~/lessons/seccomp/jailed.txt is empty. Write three numbers: Seccomp, Seccomp_filters and NoNewPrivs of si-jailed." ;;
esac
[ -z "${extra:-}" ] || fail "jailed.txt should hold exactly three numbers on one line."
[ "${a:-}" = "$mode" ] || fail "The first number should be the Seccomp mode of si-jailed, and \"${a:-}\" isn't it. Read it from /proc/$pid/status."
[ "${b:-}" = "$filters" ] || fail "The second number should be Seccomp_filters. Remember that the filter Docker installed counts too."
[ "${c:-}" = "$nnp" ] || fail "The third number should be NoNewPrivs of si-jailed."
pass "Seccomp $mode, $filters filter(s), NoNewPrivs $nnp. One of those filters is Docker's own: it was installed before your shell started and can't be removed."
