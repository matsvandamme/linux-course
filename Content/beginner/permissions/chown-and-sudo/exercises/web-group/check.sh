set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
site=$LEARNER_HOME/lessons/chown-and-sudo/site

[ -d "$site" ] && [ "$(find "$site" -type f | wc -l)" -eq 3 ] || fail "The site folder or some of its files are missing. Use Reset Lesson to put them back."

wrong_owner=$(find "$site" ! -user learner -printf '%u %P\n' | head -n 1)
if [ -n "$wrong_owner" ]; then
    set -- $wrong_owner
    fail "${2:-site} now belongs to $1. Only the group should change; you should stay the owner."
fi
total=$(find "$site" | wc -l)
web=$(find "$site" -group www-data | wc -l)
[ "$web" -eq "$total" ] && pass "Everything in site is learner:www-data. With g=rX, nginx can read the pages while only you can change them."
[ "$web" -gt 0 ] && fail "$web of $total items have the group www-data. Change the rest too: -R does a whole tree."
fail "site still has the group learner. You aren't a member of www-data, so changing to it needs root."
