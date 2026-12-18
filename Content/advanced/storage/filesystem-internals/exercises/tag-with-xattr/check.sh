set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
f=$LEARNER_HOME/lessons/filesystem-internals/budget.ods

[ -f "$f" ] || fail "budget.ods is missing. Use Reset Lesson to recreate it."
status=$(getfattr --absolute-names -n user.status --only-values "$f" 2>/dev/null)
approved=$(getfattr --absolute-names -n user.approved-by --only-values "$f" 2>/dev/null)
has_approved=0
getfattr --absolute-names -n user.approved-by "$f" >/dev/null 2>&1 && has_approved=1

if [ $has_approved -eq 0 ]; then
    names=$(getfattr --absolute-names -d "$f" 2>/dev/null | awk -F= '/^user\./ && $1 != "user.status" { print $1 }' | paste -sd, -)
    [ -n "$names" ] && fail "budget.ods has $names, but no user.approved-by attribute. Check the spelling of the name, including the user. prefix."
    fail "budget.ods has no user.approved-by attribute yet."
fi
[ "$approved" = finance ] || fail "user.approved-by is \"$approved\"; it should be finance."
getfattr --absolute-names -n user.status "$f" >/dev/null 2>&1 && fail "user.approved-by is set. Now remove the old user.status attribute (it still says \"$status\")."
pass "Approved by finance, and the draft status is gone. Remember that plain cp would drop these attributes."
