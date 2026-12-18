set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh

line=$(getent gshadow qa) || fail "The group qa is missing. Use Reset Lesson to recreate it."
admins=$(printf '%s' "$line" | cut -d: -f3)
case ",$admins," in
    *,erin,*) pass "erin is an administrator of qa (field 3 of its gshadow line), so she can run gpasswd -a and -d on qa herself." ;;
esac
if id -nG erin 2>/dev/null | tr ' ' '\n' | grep -x qa >/dev/null; then
    fail "erin is a member of qa, but a member isn't an administrator. Administrators are stored in /etc/gshadow; see gpasswd's -A option."
fi
fail "qa has no administrators yet: field 3 of its gshadow line is empty."
