set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
rule=/etc/udev/rules.d/99-hw-main-disk.rules

[ -e /sys/block/vda ] || fail "This machine has no disk called vda, so this exercise can't be checked here."
[ -f "$rule" ] || fail "There's no $rule yet. Create it with sudo, for example with sudo nano."
if ! errors=$(runuser -u "$LEARNER" -- udevadm verify --no-summary "$rule" 2>&1); then
    first=$(printf '%s\n' "$errors" | head -n 1)
    fail "udevadm verify complains about your rule: ${first#"$rule":}"
fi
grep -v -E '^[[:space:]]*#' "$rule" | grep -E 'KERNELS=="' >/dev/null \
    || fail "Your rule doesn't match on KERNELS. Match the PCI address of vda's controller with KERNELS==\"…\", as udevadm info -a shows it."

# Let udev evaluate every rule for each block device, as the learner: udevadm test as root
# would create the links for real.
links_of() { runuser -u "$LEARNER" -- udevadm test "/sys/class/block/$1" 2>/dev/null | awk -F= '$1 == "DEVLINKS" { print $2 }'; }
has_link() { printf '%s\n' "$(links_of "$1")" | tr ' ' '\n' | grep -x /dev/main-disk >/dev/null; }

has_link vda || fail "udevadm test /sys/class/block/vda shows no /dev/main-disk link. Check the KERNELS value and the symlink name."
for dev in /sys/class/block/*; do
    name=${dev##*/}
    [ "$name" = vda ] && continue
    case $name in loop*|ram*|nbd*) continue ;; esac
    if has_link "$name"; then
        case $name in
            vda[0-9]*) fail "The partition $name gets /dev/main-disk too, because vda's controller is its ancestor as well. Add a match that only whole disks pass, such as ENV{DEVTYPE}==\"disk\"." ;;
            *) fail "$name gets /dev/main-disk as well. Match only the controller that vda is attached to." ;;
        esac
    fi
done
pass "udev would give vda, and only vda, the link /dev/main-disk, based on where the disk is attached rather than the name the kernel gave it."
