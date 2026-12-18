set -euo pipefail
# In the intr line, field 2 is the total and field 3 onwards are IRQ 0, 1, 2, ...
awk '/^intr / { best = 3; for (i = 4; i <= NF; i++) if ($i > $best) best = i; print best - 3 }' /proc/stat \
    > /home/learner/lessons/interrupts-and-dma/busiest-irq
