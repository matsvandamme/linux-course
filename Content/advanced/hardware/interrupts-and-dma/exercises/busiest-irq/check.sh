set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
answer_file=$LEARNER_HOME/lessons/interrupts-and-dma/busiest-irq

[ -f "$answer_file" ] || fail "There's no file called busiest-irq in ~/lessons/interrupts-and-dma yet."
answer=$(tr -d '[:space:]' < "$answer_file")
[ -n "$answer" ] || fail "busiest-irq is empty. Write an IRQ number into it."
[[ $answer =~ ^[0-9]+$ ]] || fail "busiest-irq should contain just an IRQ number, such as 7; it contains \"$answer\"."

# Recompute from /proc/stat: IRQ n is field n+3.
read -r best best_count mine total < <(awk -v n="$answer" '/^intr / {
    best = 3; for (i = 4; i <= NF; i++) if ($i > $best) best = i
    f = n + 3; mine = (f <= NF) ? $f : -1
    print best - 3, $best, mine, $2 }' /proc/stat)

[ "$mine" -ge 0 ] 2>/dev/null || fail "There's no IRQ $answer in /proc/stat. Count the columns again: the first number after intr is the total."
[ "$answer" = "$best" ] && pass "Right: IRQ $best has fired $best_count times since the VM booted. Look up its actions in /sys/kernel/irq/$best to see who handles it."
# Counters keep climbing; accept an answer that is within 10% of the leader.
if [ "$best_count" -gt 0 ] && [ $(( mine * 100 )) -ge $(( best_count * 90 )) ]; then
    pass "IRQ $answer is neck and neck with IRQ $best (within 10%), so the lead can change from one second to the next. Either answer is fair."
fi
[ "$mine" = "$total" ] && fail "That number is the total of all interrupts, not an IRQ. The first number after intr is the total."
fail "IRQ $answer has $mine interrupts, but another IRQ has many more. Remember that the first number after intr is the total, and the next one is IRQ 0."
