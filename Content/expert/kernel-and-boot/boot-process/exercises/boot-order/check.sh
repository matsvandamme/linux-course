set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/boot-process
order=(firmware bootloader kernel initramfs switch-root systemd default-target)

[ -f "$ws/order.txt" ] || fail "There's no order.txt in ~/lessons/boot-process yet. Put the stages from stages.txt in boot order, one per line."

mapfile -t got < <(tr 'A-Z' 'a-z' < "$ws/order.txt" | sed 's/^[[:space:]]*//; s/[[:space:]]*$//' | grep -v '^$')

[ "${#got[@]}" -gt 0 ] || fail "order.txt is empty."
for g in "${got[@]}"; do
    printf '%s\n' "${order[@]}" | grep -xF -- "$g" >/dev/null || fail "order.txt has \"$g\", which isn't one of the seven stages in stages.txt. Copy the names exactly."
done
[ "${#got[@]}" -eq "${#order[@]}" ] || fail "order.txt has ${#got[@]} stages; stages.txt has ${#order[@]}. List each stage exactly once."

for i in "${!order[@]}"; do
    if [ "${got[$i]}" != "${order[$i]}" ]; then
        fail "Position $((i + 1)) isn't right: \"${got[$i]}\" can't run there. Ask what has to exist before it, and who starts it."
    fi
done
pass "That's the baton relay: each stage exists to find and start the next one, and PID 1 comes only after the initramfs has switched root."
