set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/working-faster
target=$ws/this-directory-has-a-really-long-name-so-let-tab-complete-it

terminal_is_open || fail "Your terminal isn't connected. Start the environment, then try again."
terminal_is_in "$target" && pass "You're in, and completion did most of the typing."
terminal_is_in "$ws/this-directory-is-a-decoy" && fail "That's the decoy. Go back with cd .. and look for the name that continues with -has-."
where=$(terminal_cwds | head -n 1)
fail "Your terminal is in $(pretty_path "$where"). Use cd with Tab completion to reach the long folder in ~/lessons/working-faster."
