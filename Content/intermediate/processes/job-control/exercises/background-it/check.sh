set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh

terminal_is_open || fail "Your terminal isn't connected. Start the environment, then try again."
shells=" $(terminal_shell_pids | tr '\n' ' ') "

background=no; foreground=no; stopped=no
while read -r pid ppid stat; do
    case $shells in *" $ppid "*) ;; *) continue ;; esac
    case $stat in
        T*) stopped=yes ;;
        *+*) foreground=yes ;;
        *) background=yes ;;
    esac
done < <(ps -u "$LEARNER" -o pid=,ppid=,stat=,comm= | awk '$4 == "fetcher" { print $1, $2, $3 }')

[ "$background" = yes ] && pass "fetcher is running in the background of your terminal, and your prompt is free. jobs shows it as Running."
[ "$stopped" = yes ] && fail "fetcher is suspended, so it's not making progress. Let it continue in the background."
[ "$foreground" = yes ] && fail "fetcher is running in the foreground, so your prompt is blocked. Suspend it, then move it to the background."
fail "There's no fetcher running in your terminal. Start ~/lessons/job-control/fetcher first."
