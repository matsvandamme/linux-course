set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
record=/var/lib/linuxcourse/storage-disk-usage-hog

[ -f "$record" ] || fail "The server tree isn't set up. Use Reset Lesson to build it."
hog=$(head -n 1 "$record")
missing=()
while IFS= read -r f; do
    [ -e "$f" ] || missing+=("$(pretty_path "$f")")
done < <(tail -n +2 "$record")

if [ ${#missing[@]} -gt 0 ]; then
    case " ${missing[*]} " in
        *vm-disk.img*) fail "You deleted backups/vm-disk.img. It looks enormous in ls, but it's sparse and uses no space. Reset the lesson and compare du with ls -l." ;;
    esac
    fail "${#missing[@]} file(s) that weren't the hog are gone, for example ${missing[0]}. Reset the lesson and delete only the biggest one."
fi
[ -e "$hog" ] && fail "The biggest space user is still there. Find it with du, not ls: ls shows apparent sizes."
pass "Freed 24 MiB: $(pretty_path "$hog") was the real hog, while the 2 GiB vm-disk.img uses no blocks at all."
