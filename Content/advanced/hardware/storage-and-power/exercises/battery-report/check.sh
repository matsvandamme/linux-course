set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
script=$LEARNER_HOME/lessons/storage-and-power/battery.sh

[ -f "$script" ] || fail "There's no battery.sh in ~/lessons/storage-and-power yet."
run() { runuser -u "$LEARNER" -- timeout 5 bash "$script" "$@" 2>/dev/null; }

# 1. This container has no power supplies at all.
out=$(run)
[ "$out" = "no battery" ] || fail "On this machine, which has no batteries, bash battery.sh should print exactly \"no battery\". It printed: \"$(printf '%s' "$out" | head -n 1)\""

# 2 and 3. Fake sysfs trees, laid out like a laptop's.
tree=$(mktemp -d)
trap 'rm -rf "$tree"' EXIT
chmod 755 "$tree"
supply() { # root name type [capacity status]
    local dir=$1/class/power_supply/$2
    mkdir -p "$dir"; echo "$3" > "$dir/type"
    if [ "$3" = Battery ]; then echo "$4" > "$dir/capacity"; echo "$5" > "$dir/status"; else echo 1 > "$dir/online"; fi
}
c1=$(( RANDOM % 90 + 5 )); c2=$(( RANDOM % 90 + 5 ))
supply "$tree/laptop" AC Mains
supply "$tree/laptop" BAT0 Battery "$c1" Discharging
supply "$tree/two" ADP1 Mains
supply "$tree/two" BAT0 Battery "$c2" Charging
supply "$tree/two" BAT1 Battery 100 Full
supply "$tree/two" usb-c0 USB
chmod -R a+rX "$tree"

out=$(run "$tree/laptop")
want="BAT0 $c1% Discharging"
[ "$out" = "$want" ] || fail "With a laptop-like tree (an AC adapter and BAT0), battery.sh should print \"$want\" but printed \"$(printf '%s' "$out" | head -n 1)\". Use the directory given as \$1 instead of /sys, and skip supplies whose type isn't Battery."

out=$(run "$tree/two" | sort)
want=$(printf 'BAT0 %s%% Charging\nBAT1 100%% Full\n' "$c2")
[ "$out" = "$want" ] || fail "With two batteries, a mains adapter and a USB supply, battery.sh printed \"$(printf '%s' "$out" | paste -sd'|' -)\" instead of one line per battery. Check that you loop over every supply."
pass "battery.sh reads the power_supply class correctly: it printed \"no battery\" here and the right lines for two fake laptops."
