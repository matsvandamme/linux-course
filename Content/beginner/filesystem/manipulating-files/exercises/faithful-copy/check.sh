set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/manipulating-files
src=$ws/project
dst=$ws/project-backup

[ -d "$src" ] || fail "~/lessons/manipulating-files/project is missing. Use Reset Lesson to bring it back."
[ -e "$dst" ] || fail "There's no project-backup in ~/lessons/manipulating-files yet."
[ -d "$dst" ] || fail "project-backup exists but isn't a directory. Remove it with rm and copy the whole folder."

missing=()
redated=()
while IFS= read -r rel; do
    if [ ! -f "$dst/$rel" ] || ! cmp -s "$src/$rel" "$dst/$rel"; then
        missing+=("$rel")
    elif [ "$(stat -c %Y "$src/$rel")" != "$(stat -c %Y "$dst/$rel")" ]; then
        redated+=("$rel")
    fi
done < <(cd "$src" && find . -type f -printf '%P\n' | sort)

if [ ${#missing[@]} -gt 0 ]; then
    [ -d "$dst/project" ] && fail "The copy landed in project-backup/project, because project-backup already existed. Remove project-backup with rm -r and copy again."
    fail "project-backup is missing ${missing[0]} or has different contents. Remove it with rm -r and copy the whole project folder again."
fi
if [ ${#redated[@]} -gt 0 ]; then
    fail "All the files are there, but ${redated[0]} is dated $(date -d "@$(stat -c %Y "$dst/${redated[0]}")" +%F), not like the original. Remove project-backup with rm -r and copy with the option that preserves timestamps."
fi
pass "project-backup is a faithful copy: same contents, same dates. That's what cp -a is for."
