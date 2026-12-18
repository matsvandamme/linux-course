set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/boot-process
rec=/var/lib/linuxcourse/kb-boot-grub
file=$ws/grub

[ -s "$rec" ] || fail "The exercise isn't set up. Use Reset Lesson to start it again."
[ -f "$file" ] || fail "The file ~/lessons/boot-process/grub is gone. Reset Lesson restores it."
secs=$(sed -n 's/^secs=//p' "$rec"); unit=$(sed -n 's/^unit=//p' "$rec")

# The file is shell, and it's valid shell if bash can parse it (-n never runs anything).
runuser -u learner -- bash -n "$file" 2>/dev/null || fail "The file isn't valid shell any more (bash -n rejects it). Check the quotes."

# The last assignment of a variable wins, as in a shell. Read it without ever sourcing the file.
var() {
    awk -v k="$1" '
        /^[ \t]*#/ { next }
        { line=$0; sub(/^[ \t]+/, "", line) }
        index(line, k "=") == 1 { v=substr(line, length(k) + 2); found=1 }
        END { if (found) print v }' "$file" | sed -e 's/^"\(.*\)"$/\1/' -e "s/^'\(.*\)'\$/\1/"
}

style=$(var GRUB_TIMEOUT_STYLE)
timeout=$(var GRUB_TIMEOUT)
cmd=$(var GRUB_CMDLINE_LINUX_DEFAULT)

case ${style:-menu} in
    menu) ;;
    *) fail "GRUB_TIMEOUT_STYLE is \"$style\": GRUB only counts the timeout before showing a hidden menu. For a visible menu, use menu (or remove the line)." ;;
esac
[ "$timeout" = "$secs" ] || fail "GRUB_TIMEOUT is \"${timeout:-unset}\"; task.txt asks for $secs seconds."

words=" $cmd "
case $words in *" quiet "*) fail "GRUB_CMDLINE_LINUX_DEFAULT still contains quiet." ;; esac
case $words in *" splash "*) fail "GRUB_CMDLINE_LINUX_DEFAULT still contains splash." ;; esac
case $words in *" console=ttyS0,115200 "*) ;; *) fail "GRUB_CMDLINE_LINUX_DEFAULT needs the word console=ttyS0,115200 (separate it from the others with spaces)." ;; esac
case $words in *" systemd.unit=$unit "*) ;; *) fail "GRUB_CMDLINE_LINUX_DEFAULT needs the word systemd.unit=$unit." ;; esac
pass "That file would make update-grub generate a visible menu with a $secs-second wait and a command line with the serial console and $unit."
