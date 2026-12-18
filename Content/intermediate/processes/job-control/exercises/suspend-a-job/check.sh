set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh

terminal_is_open || fail "Your terminal isn't connected. Start the environment, then try again."
shells=" $(terminal_shell_pids | tr '\n' ' ') "

# Every ticker of the learner's, with its state and parent.
stopped=no; running=no
while read -r pid ppid stat; do
    case $shells in *" $ppid "*) ;; *) continue ;; esac
    case $stat in T*) stopped=yes ;; *) running=yes ;; esac
done < <(ps -u "$LEARNER" -o pid=,ppid=,stat=,comm= | awk '$4 == "ticker" { print $1, $2, $3 }')

[ "$stopped" = yes ] && pass "ticker is suspended (state T): it still exists, but gets no CPU time until you resume it. jobs lists it as Stopped."
[ "$running" = yes ] && fail "ticker is running, not suspended. Bring it to the foreground with fg if needed, then press Control-Z."
fail "There's no ticker running in your terminal. Start ~/lessons/job-control/ticker, then suspend it."
