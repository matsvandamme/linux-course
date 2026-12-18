set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/mounting
src=$ws/library
target=$ws/readonly

has_opt() { case ",$1," in *",$2,"*) return 0 ;; esac; return 1; }

[ -d "$src" ] || fail "~/lessons/mounting/library is missing. Use Reset Lesson to recreate it."
opts=$(findmnt -n -r -o OPTIONS --mountpoint "$target" 2>/dev/null | awk 'END { print }')
[ -n "$opts" ] || fail "Nothing is mounted at ~/lessons/mounting/readonly yet."
# A bind mount of library shows library's own directory: same device and inode.
if [ "$(stat -c %d:%i "$target")" != "$(stat -c %d:%i "$src")" ]; then
    fail "Something is mounted at readonly, but it isn't the library directory. Unmount it and bind-mount ~/lessons/mounting/library."
fi
has_opt "$opts" ro || fail "readonly shows the library, but it's still writable. Remount it with -o remount,bind,ro."
src_opts=$(findmnt -n -r -o OPTIONS -T "$src" 2>/dev/null | awk 'END { print }')
has_opt "$src_opts" ro && fail "The library directory itself is read-only now. Only the view at readonly should be: undo the remount on library."
pass "readonly is a read-only view of library, and library itself is still writable."
