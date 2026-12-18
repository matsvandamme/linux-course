set -euo pipefail
# The PCI device that vda hangs off, as udevadm info -a shows it in KERNELS=="…".
pci=$(udevadm info -a /sys/block/vda | awk -F'"' '/KERNELS=="[0-9a-f]+:[0-9a-f]+:[0-9a-f]+\.[0-7]"/ && !found { print $2; found = 1 }')
[ -n "$pci" ]
printf 'SUBSYSTEM=="block", ENV{DEVTYPE}=="disk", KERNELS=="%s", SYMLINK+="main-disk"\n' "$pci" \
    | sudo tee /etc/udev/rules.d/99-hw-main-disk.rules >/dev/null
