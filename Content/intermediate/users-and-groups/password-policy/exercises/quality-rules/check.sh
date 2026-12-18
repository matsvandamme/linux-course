set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
old='Carol-practice-2024'

getent passwd carol >/dev/null || fail "The account carol is missing. Use Reset Lesson to bring her back."
chage -m 0 carol
# Each try starts from carol's known password and changes it exactly as she would.
try() {
    echo "carol:$old" | chpasswd 2>/dev/null
    printf '%s\n%s\n%s\n' "$old" "$1" "$1" | runuser -u carol -- passwd 2>&1
}

short=$(try 'Tq7#rLmw9xZ')       # 11 characters, with digits
nodigit=$(try 'Tq#rLmwkxZpv')    # 12 characters, no digit
good=$(try 'Tq7#rLmw9xZp')       # 12 characters, with digits
echo "carol:$old" | chpasswd 2>/dev/null

case $good in
    *"updated successfully"*) ;;
    *) fail "Even a 12-character password with digits was refused for carol. Test it yourself with passwd as carol and read the BAD PASSWORD message." ;;
esac
case $short in
    *"updated successfully"*) fail "An 11-character password was accepted. Set the minimum length to 12." ;;
esac
case $short in
    *"shorter than 12"*) ;;
    *) fail "An 11-character password was refused, but not for being too short. Set minlen = 12." ;;
esac
case $nodigit in
    *"updated successfully"*) fail "Length is enforced, but a 12-character password without any digit was accepted. Require at least one digit." ;;
esac
pass "Passwords now need 12 characters and a digit: pwquality refused both weak passwords and accepted the strong one."
