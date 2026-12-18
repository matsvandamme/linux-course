set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/fork-and-exec
bin=$ws/launch

[ -e "$bin" ] || fail "There's no ~/lessons/fork-and-exec/launch yet. Write launch.c, then compile it with gcc -o launch launch.c."
[ -f "$bin" ] && [ -x "$bin" ] || fail "~/lessons/fork-and-exec/launch exists but isn't an executable file. Compile it with gcc -o launch launch.c."

# Runs the learner's launcher as the learner, in the workspace, and prints its last line of output.
run_launch() {
    runuser -u "$LEARNER" -- timeout 5 bash -c 'cd "$1" && shift && "$@" </dev/null 2>/dev/null | tail -n 1' _ "$ws" "$bin" "$@"
}

expect() {
    local want=$1; shift
    local got
    got=$(run_launch "$@")
    if [ "$got" != "$want" ]; then
        if [ -z "$got" ]; then
            fail "launch $* printed nothing (or didn't finish within 5 seconds). Expected the last line to be: $want"
        fi
        fail "launch $* ended with \"$got\", but the child's status means it should be \"$want\"."
    fi
}

code=$(shuf -i 1-200 -n 1)
sig=$(shuf -e 1 9 15 -n 1)

expect "exited 0" true
expect "exited $code" sh -c "exit $code"
expect "killed by signal $sig" sh -c "kill -$sig \$\$"
expect "exited 127" /nonexistent/pi-no-such-program

# Arguments must reach the child exactly as given.
out=$(runuser -u "$LEARNER" -- timeout 5 bash -c 'cd "$1" && "$2" printf "%s|" "one" "two words" </dev/null 2>/dev/null' _ "$ws" "$bin")
case $out in
    "one|two words|"*) ;;
    *) fail "launch printf '%s|' one 'two words' should print one|two words| before its status line. Pass &argv[1] to execvp unchanged." ;;
esac

# Look at the system calls: the launcher itself must fork, its child must exec the command
# directly (not through /bin/sh as system() would), and the launcher must wait.
trace=$(runuser -u "$LEARNER" -- mktemp)
runuser -u "$LEARNER" -- timeout 10 strace -f -qq -e trace=process -o "$trace" "$bin" true >/dev/null 2>&1
verdict=$(awk '
    NR == 1 { first = $1 }
    $1 == first && $2 ~ /^(clone|clone3|fork|vfork)\(/ { forked = 1 }
    $1 == first && $2 ~ /^(wait4|waitid)\(/ { waited = 1 }
    $1 != first && $2 ~ /^execve\(/ && $0 ~ /\/true"/ { execd = 1 }
    $2 ~ /^execve\("[^"]*\/(sh|dash|bash)"/ { shell = 1 }
    END { printf "%d%d%d%d", forked, waited, execd, shell }' "$trace")
rm -f "$trace"
case $verdict in
    1110) pass "Your launcher forks, the child execs the command, and the parent decodes the wait status: the same three steps every shell takes for every command." ;;
    ???1) fail "Your launcher runs the command through a shell (system() or sh -c). Call fork(), then execvp() in the child, and waitpid() in the parent." ;;
    0???) fail "The output is right, but strace shows no fork() (clone) in your launcher. Create the child with fork()." ;;
    ?0??) fail "The output is right, but strace shows your launcher never waits. Collect the child's status with waitpid()." ;;
    *) fail "strace doesn't show the child running the command with execve(). Call execvp(argv[1], &argv[1]) in the child." ;;
esac
