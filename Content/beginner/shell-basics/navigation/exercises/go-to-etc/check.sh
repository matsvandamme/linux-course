set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh

terminal_is_open || fail "Your terminal isn't connected. Start the environment, then try again."
terminal_is_in /etc && pass "You're in /etc. Have a look around with ls."
where=$(terminal_cwds | head -n 1)
fail "Your terminal is in $(pretty_path "$where"), not /etc."
