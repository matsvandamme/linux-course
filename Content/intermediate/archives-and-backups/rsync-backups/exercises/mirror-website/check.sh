set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/rsync-backups
w=$ws/website
m=$ws/mirror

[ -d "$w" ] || fail "The website folder is missing. Use Reset Lesson to get it back."
[ -d "$m" ] || fail "The mirror folder is missing. Run rsync with mirror/ as the destination."
[ -d "$m/website" ] && fail "There's a website folder inside mirror: without a trailing slash, rsync copies the folder itself. Remove mirror/website and add a / after the source."
[ -e "$m/winter-sale.html" ] && fail "mirror still has winter-sale.html, which the website no longer has. rsync only removes extra files when you ask it to; try a dry run with -n first."
diff -rq "$w" "$m" >/dev/null 2>&1 || fail "mirror doesn't match website yet. Compare them with diff -r website mirror."
while IFS= read -r f; do
    if [ "$(stat -c %Y "$w/$f")" != "$(stat -c %Y "$m/$f")" ]; then
        fail "The contents match, but $f has a different modification time in mirror. -a keeps timestamps, and so lets the next run skip unchanged files."
    fi
done < <(find "$w" -type f -printf '%P\n')
pass "mirror is an exact copy of website: same files, same contents, same times, and nothing extra."
