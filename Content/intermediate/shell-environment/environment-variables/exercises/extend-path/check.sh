set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/environment-variables
seen=$ws/path-seen.txt
bin=$ws/bin

[ -f "$seen" ] || fail "course-tip hasn't run yet. Add its folder to the end of PATH, then type course-tip on its own."
path=$(head -n 1 "$seen")

# Find the position of the bin folder and of /usr/bin among the PATH entries.
bin_at=0; usr_at=0; tilde=no; i=0
IFS=: read -r -a entries <<< "$path"
for entry in "${entries[@]}"; do
    i=$((i + 1))
    entry=${entry%/}
    case $entry in
        "~/lessons/environment-variables/bin") tilde=yes; entry=$bin ;;
    esac
    [ "$entry" = "$bin" ] && [ "$bin_at" -eq 0 ] && bin_at=$i
    [ "$entry" = /usr/bin ] && [ "$usr_at" -eq 0 ] && usr_at=$i
done

[ "$usr_at" -eq 0 ] && fail "course-tip ran with a PATH that no longer contains /usr/bin, so you replaced PATH instead of extending it. Start a fresh shell with /bin/bash -l and add the folder with \$PATH: in front."
[ "$bin_at" -eq 0 ] && fail "course-tip ran, but its folder wasn't in PATH: you must have run it by its path. Add the folder to PATH and run it by name."
[ "$bin_at" -lt "$usr_at" ] && fail "The folder is in PATH, but in front of /usr/bin, so its commands would win over the system's. Put it at the end this time."
[ "$tilde" = yes ] && pass "course-tip ran from the end of PATH. One detail: PATH holds a literal ~, which bash understands but most other programs don't. \$HOME is the safer spelling."
pass "course-tip ran from the end of your PATH, so system commands still take priority."
