set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
answer_file=$LEARNER_HOME/lessons/drivers-and-modules/loaded.txt

[ -f "$answer_file" ] || fail "There's no loaded.txt in ~/lessons/drivers-and-modules yet."
truth=$(awk '{ print $1 }' /proc/modules | sort -u)
answer=$(awk 'NF { print $1 }' "$answer_file" | sort -u)
[ -n "$answer" ] || fail "loaded.txt is empty. Write one module name per line into it."

grep -x Module <<<"$answer" >/dev/null && fail "loaded.txt contains \"Module\", which is lsmod's column header, not a module. Skip the first line."
extra=$(comm -13 <(printf '%s\n' "$truth") <(printf '%s\n' "$answer") | paste -sd' ' -)
missing=$(comm -23 <(printf '%s\n' "$truth") <(printf '%s\n' "$answer") | paste -sd' ' -)
if [ -n "$extra" ]; then
    case " $extra " in
        *" virtio_"*) fail "Not loaded as modules: $extra. Virtio drivers are built into this kernel, so lsmod doesn't list them." ;;
    esac
    fail "These aren't loaded modules right now: $extra. Take the names from lsmod or /proc/modules."
fi
[ -n "$missing" ] && fail "Still missing: $missing."
pass "Right: $(printf '%s\n' "$truth" | wc -l | tr -d ' ') modules, the same list lsmod reads from /proc/modules. Everything else this kernel does is built in."
