set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh

rec=/var/lib/linuxcourse/containers/images-overlay
[ -f "$rec" ] || fail "The exercise isn't set up. Use Reset Lesson to prepare it."
edit=$(sed -n 's/^edit=//p' "$rec"); remove=$(sed -n 's/^remove=//p' "$rec")
keep=$(sed -n 's/^keep=//p' "$rec"); mark=$(sed -n 's/^mark=//p' "$rec")
ws=$LEARNER_HOME/lessons/images-and-layers
base=$ws/layers/base
merged=$ws/merged

opts=$(findmnt -n -t overlay -o OPTIONS --mountpoint "$merged" 2>/dev/null | head -n 1)
[ -n "$opts" ] || fail "Nothing is mounted on ~/lessons/images-and-layers/merged. Mount an overlay there: mount -t overlay overlay -o lowerdir=...,upperdir=...,workdir=... merged."
lower=$(tr ',' '\n' <<< "$opts" | sed -n 's/^lowerdir=//p')
upper=$(tr ',' '\n' <<< "$opts" | sed -n 's/^upperdir=//p')
[ -n "$upper" ] || fail "The overlay on merged has no upperdir, so it is read-only and nothing can be copied up."
case "$upper" in /*) ;; *) fail "The overlay's upperdir is recorded as \"$upper\", a relative path I can't follow. Mount again with absolute paths." ;; esac
if ! tr ':' '\n' <<< "$lower" | grep -Fx "$base" >/dev/null; then
    fail "The overlay's lowerdir is \"$lower\", but the read-only layer should be $(pretty_path "$base")."
fi

[ -f "$merged/$edit" ] || fail "$edit has disappeared from the merged view."
grep -Fx "$mark" "$merged/$edit" >/dev/null || fail "The merged view of $edit doesn't contain the line $mark yet. Append it there."
[ ! -e "$merged/$remove" ] || fail "$remove is still visible in the merged view. Delete it there."
[ -f "$merged/$keep" ] || fail "$keep should still be visible in the merged view."

grep -F "$mark" "$base/$edit" >/dev/null && fail "The line landed in the lower layer's own file. Make the change in the merged view, not in layers/base: the lower layer must stay read-only."
[ -f "$upper/$edit" ] && [ ! -L "$upper/$edit" ] || fail "$edit hasn't been copied up into the upperdir."
grep -Fx "setting=original" "$upper/$edit" >/dev/null || fail "The copy of $edit in the upperdir lost its original content."
[ "$(stat -c '%F %t:%T' "$upper/$remove" 2>/dev/null)" = "character special file 0:0" ] || fail "There's no whiteout for $remove in the upperdir. A whiteout is a character device 0/0, created when you delete the file from the merged view."
[ ! -e "$upper/$keep" ] || fail "$keep was copied up even though nobody changed it."
pass "$edit was copied up (the lower layer still holds the original), and $remove is hidden by a whiteout: a character device 0/0 in the upperdir."
