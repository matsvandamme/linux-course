set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh

terminal_is_open || fail "Your terminal isn't connected. Start the environment, then try again."

# A terminal shell sitting in its own /proc/<PID> folder? (Read as the learner: root can't read cwd links here.)
for pid in $(terminal_shell_pids); do
    cwd=$(runuser -u "$LEARNER" -- readlink "/proc/$pid/cwd" 2>/dev/null || true)
    if [ "$cwd" = "/proc/$pid" ]; then
        pass "You're in /proc/$pid, your shell's own folder. Try cat status there: it's the kernel's report on your shell."
    fi
done

where=$(terminal_cwds | head -n 1)
case "$where" in
    /proc/[0-9]*) fail "You're in $where, but that's the folder of a different process. Use \$\$, which expands to your own shell's PID." ;;
    /proc) fail "You're in /proc itself. Go one level deeper, into the folder named after your shell's PID (\$\$)." ;;
esac
fail "Your terminal is in $(pretty_path "$where"). Go to /proc/\$\$, the folder named after your shell's PID."
