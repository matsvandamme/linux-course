set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/mounting
target=$ws/scratch

has_opt() { case ",$1," in *",$2,"*) return 0 ;; esac; return 1; }

# The topmost mount at the target is the one that counts.
line=$(findmnt -n -r -o FSTYPE,OPTIONS --mountpoint "$target" 2>/dev/null | awk 'END { print }')
if [ -z "$line" ]; then
    other=$(findmnt -n -r -o TARGET -t tmpfs 2>/dev/null | awk -v ws="$ws" 'index($0, ws) == 1 || $0 == "/mnt" || index($0, "/mnt/") == 1 { print; exit }')
    [ -n "$other" ] && fail "There's a tmpfs at $(pretty_path "$other"), but none at ~/lessons/mounting/scratch."
    fail "Nothing is mounted at ~/lessons/mounting/scratch yet."
fi
read -r fstype opts <<<"$line"
[ "$fstype" = tmpfs ] || fail "~/lessons/mounting/scratch has a $fstype mount, not tmpfs. Unmount it with sudo umount and mount a tmpfs."
missing=()
has_opt "$opts" size=16384k || missing+=("a size of 16 MiB (it's $(awk -v RS=, -F= '$1 == "size" { print $2 }' <<<"$opts"))")
has_opt "$opts" noexec || missing+=("noexec")
has_opt "$opts" nosuid || missing+=("nosuid")
if [ ${#missing[@]} -gt 0 ]; then
    fail "The tmpfs is there, but it's missing $(IFS=';'; echo "${missing[*]}" | sed 's/;/ and /g'). Fix it in place with sudo mount -o remount,…"
fi
pass "A 16 MiB tmpfs with noexec and nosuid. Its contents live in memory and vanish at unmount."
