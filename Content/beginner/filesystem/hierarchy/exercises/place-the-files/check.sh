set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
root=$LEARNER_HOME/lessons/hierarchy/myroot

[ -d "$root" ] || fail "~/lessons/hierarchy/myroot is missing. Create it with mkdir, or use Reset Lesson."

# Where (relative to myroot) the learner put a file with this name, if anywhere.
found() {
    find "$root" -name "$1" -printf '%P\n' 2>/dev/null | head -n 1
}

prog=usr/local/bin/weather
log=var/log/weather.log

if [ ! -f "$root/$prog" ]; then
    at=$(found weather)
    case "$at" in
        "") fail "There's no weather program in myroot yet. Programs go in a bin folder, and ones you install by hand belong under usr/local." ;;
        usr/bin/weather) fail "weather is in myroot/usr/bin, which belongs to the system's packages. Software you install by hand goes under usr/local." ;;
        bin/weather) fail "weather is in myroot/bin, which on Ubuntu is only a link into usr/bin, the packages' territory. Hand-installed software goes under usr/local." ;;
        *) fail "weather is at myroot/$at. A program belongs in a bin folder, and one you install by hand goes under usr/local." ;;
    esac
fi

if [ ! -f "$root/etc/weather.conf" ] && [ ! -f "$root/usr/local/etc/weather.conf" ]; then
    at=$(found weather.conf)
    [ -z "$at" ] && fail "The program is in place. Now weather.conf: where does configuration live?"
    fail "weather.conf is at myroot/$at. Configuration files belong in etc."
fi

if [ ! -f "$root/$log" ]; then
    at=$(found weather.log)
    [ -z "$at" ] && fail "Program and configuration are in place. Now weather.log: which folder holds logs?"
    case "$at" in
        usr/*|etc/*) fail "weather.log is at myroot/$at, but a log changes all the time. Variable data lives under var." ;;
        *) fail "weather.log is at myroot/$at. Logs have a folder of their own under var." ;;
    esac
fi

pass "Program in usr/local/bin, settings in etc, log in var/log: a layout any Linux admin would recognise."
