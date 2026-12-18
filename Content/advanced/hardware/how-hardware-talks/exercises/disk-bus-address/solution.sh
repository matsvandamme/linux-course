set -euo pipefail
# In lshw -businfo, a disk is listed right under the PCI controller (pci@domain:bus:slot.function) it hangs off.
addr=$(sudo lshw -businfo 2>/dev/null | awk '$1 ~ /^pci@/ { last = $1 } $2 == "vda" { sub("^pci@", "", last); print last; exit }')
[ -n "$addr" ]
printf '%s\n' "$addr" > /home/learner/lessons/how-hardware-talks/disk-bus
