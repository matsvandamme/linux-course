# Helpers shared by Linux Course check, setup and reset scripts.
# Scripts run as root through `docker exec` and source this file; it is not secret.

LEARNER=learner
LEARNER_HOME=/home/learner

# The learner's terminal shells are inspected *as the learner*: reading another user's
# /proc/<pid>/environ or /proc/<pid>/cwd is a ptrace-mode access check, and Docker's default
# capability set has no CAP_SYS_PTRACE, so even root gets "Permission denied" for them.
_as_learner() {
    if [ "$(id -u)" -eq 0 ]; then runuser -u "$LEARNER" -- "$@"; else "$@"; fi
}

# PIDs of the learner's terminal shells: bash processes started by the app's terminal, which
# sets LINUXCOURSE_TERMINAL=1 in their environment. Nested shells inherit the marker.
terminal_shell_pids() {
    _as_learner bash -c '
        for pid in $(pgrep -u "$1" -x bash || true); do
            [ "$pid" = "$$" ] && continue   # skip this inspecting shell; others may exit mid-loop
            if { tr "\0" "\n" < "/proc/$pid/environ"; } 2>/dev/null | grep -qx "LINUXCOURSE_TERMINAL=1"; then
                printf "%s\n" "$pid"
            fi
        done' _ "$LEARNER"
}

# The current working directory of each terminal shell, one per line.
terminal_cwds() {
    local pid
    for pid in $(terminal_shell_pids); do
        _as_learner readlink "/proc/$pid/cwd" 2>/dev/null || true
    done
}

# Succeeds when any terminal shell is currently in directory "$1".
terminal_is_in() {
    terminal_cwds | grep -qxF -- "$1"
}

# Succeeds when at least one terminal shell is running.
terminal_is_open() {
    [ -n "$(terminal_shell_pids)" ]
}

# Ends every terminal shell (used by Reset Lesson; the app then opens a fresh session).
end_terminal_sessions() {
    local pid
    for pid in $(terminal_shell_pids); do
        kill -HUP "$pid" 2>/dev/null || true
    done
}

# For reference solutions only (they run as the learner): starts a background shell that
# behaves like a terminal sitting in directory "$1", so checks that read the terminal's
# directory can be verified without a person at the keyboard.
simulate_terminal_in() {
    LINUXCOURSE_TERMINAL=1 setsid bash -c 'cd "$1" && while :; do sleep 60; done' _ "$1" </dev/null >/dev/null 2>&1 &
    sleep 0.3
}

# Prints a path with the learner's home directory abbreviated to ~.
pretty_path() {
    case $1 in
        "$LEARNER_HOME") printf '~' ;;
        "$LEARNER_HOME"/*) printf '~%s' "${1#"$LEARNER_HOME"}" ;;
        *) printf '%s' "$1" ;;
    esac
}

# Creates the lesson workspace ~/lessons/<slug>, owned by the learner.
make_workspace() {
    install -d -o "$LEARNER" -g "$LEARNER" "$LEARNER_HOME/lessons" "$LEARNER_HOME/lessons/$1"
}

pass() { printf '%s\n' "$*"; exit 0; }
fail() { printf '%s\n' "$*"; exit 1; }
