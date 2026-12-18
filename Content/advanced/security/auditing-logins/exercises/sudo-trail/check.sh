set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
record=/var/lib/linuxcourse/security-auditing-backdoor
[ -f "$record" ] || fail "sec-gus's session isn't set up. Use Reset Lesson to generate it."
path=$(cat "$record")

visudo -cq >/dev/null 2>&1 || fail "visudo -c reports a syntax error. Fix the sudoers files before anything else."
if getent passwd sec-gus >/dev/null; then
    case $(sudo -l -U sec-gus 2>&1) in
        *"is not allowed to run sudo"*) ;;
        *) fail "sec-gus can still run commands as root. Remove the rule that grants it." ;;
    esac
elif grep -rqs 'sec-gus' /etc/sudoers /etc/sudoers.d; then
    fail "You deleted sec-gus, but its sudo rule is still there, waiting for the next account with that name. Remove the rule too."
fi
if [ -e "$path" ] && [ -u "$path" ]; then
    fail "sec-gus's sudo commands left a setuid-root program behind, and it's still there. Read the COMMAND= entries in /var/log/auth.log."
fi
left=$(find /var/tmp -xdev -type f -perm -4000 2>/dev/null | head -n 1)
[ -n "$left" ] && fail "There's still a setuid file in /var/tmp."
pass "The setuid copy of bash ($path) is gone and sec-gus has no sudo rights left. sudo's log told you exactly what was run."
