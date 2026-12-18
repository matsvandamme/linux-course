set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/lsm/landlock
[ -f "$ws/restrict.c" ] && [ -f /opt/si-lsm/main.c ] || fail "The Landlock exercise isn't set up. Use Reset Lesson to create it."

tmp=$(mktemp -d)
chmod 755 "$tmp"
cp "$ws/restrict.c" "$tmp/restrict.c"
cp /opt/si-lsm/main.c "$tmp/main.c"
chmod 644 "$tmp/restrict.c" "$tmp/main.c"
if ! gcc -w -o "$tmp/sandbox" "$tmp/main.c" "$tmp/restrict.c" >/dev/null 2>&1; then
    rm -rf "$tmp"
    fail "restrict.c doesn't compile. Run gcc -Wall -o sandbox main.c restrict.c in ~/lessons/lsm/landlock and read the first error."
fi
mkdir "$tmp/in" "$tmp/out"
touch "$tmp/out/old.txt"
chown -R learner:learner "$tmp/in" "$tmp/out"
chmod 755 "$tmp/sandbox"
out=$(cd "$tmp" && timeout 10 runuser -u learner -- "$tmp/sandbox" "$tmp/in" "$tmp/out" 2>&1)
status=$?
inside_ok=no
[ -f "$tmp/in/new.txt" ] && inside_ok=yes
rm -rf "$tmp"
if [ $status -ne 0 ]; then
    first=$(printf '%s\n' "$out" | awk 'NR == 1')
    fail "The program stopped early (status $status): ${first:-no output}. Is a mask still 0 (landlock_create_ruleset refuses an empty set)?"
fi

res() { printf '%s\n' "$out" | awk -v k="$1" '$1 == k { print $2 }'; }
[ "$(res read-etc)" = "0" ] || fail "Reading /etc/hostname fails now. Reading must stay unrestricted: don't handle the read rights."
[ "$(res create-inside)" = "0" ] && [ "$inside_ok" = yes ] || fail "Creating a file inside the allowed directory fails. The rule has to allow what the ruleset handles, beneath that directory."
[ "$(res create-outside)" = "13" ] || fail "Creating a file outside the allowed directory still works (or fails differently). Handle LANDLOCK_ACCESS_FS_MAKE_REG."
[ "$(res write-existing-outside)" = "13" ] || fail "An existing file outside the directory can still be opened for writing. Handle LANDLOCK_ACCESS_FS_WRITE_FILE."
[ "$(res unlink-outside)" = "13" ] || fail "A file outside the directory can still be deleted. Handle LANDLOCK_ACCESS_FS_REMOVE_FILE."
[ "$(res mkdir-outside)" = "13" ] || fail "A directory can still be created outside. Handle LANDLOCK_ACCESS_FS_MAKE_DIR."
pass "Writes work below the allowed directory and fail with EACCES everywhere else, and no root or system-wide policy was involved."
