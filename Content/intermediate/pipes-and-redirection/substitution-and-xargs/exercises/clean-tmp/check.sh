set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
cache=$LEARNER_HOME/lessons/substitution-and-xargs/cache

[ -d "$cache" ] || fail "The cache folder is gone. Use Reset Lesson to bring it back, then delete only the .tmp files."
lost=()
for f in 2025/old drafts/draft 2025/notes.txt drafts/keep.md; do
    [ -e "$cache/$f" ] || lost+=("$f")
done
for f in "${lost[@]}"; do
    case $f in
        2025/old) fail "cache/2025/old was deleted, but it isn't a .tmp file: xargs split \"old report.tmp\" at the space and passed \"cache/2025/old\" to rm. Use Reset Lesson, then try find -print0 with xargs -0." ;;
        drafts/draft) fail "cache/drafts/draft was deleted, but it isn't a .tmp file: xargs split \"draft 1.tmp\" at the space and passed \"cache/drafts/draft\" to rm. Use Reset Lesson, then try find -print0 with xargs -0." ;;
    esac
done
[ ${#lost[@]} -gt 0 ] && fail "Some files that aren't .tmp were deleted (${lost[*]}). Use Reset Lesson and delete only names ending in .tmp."
left=$(find "$cache" -name '*.tmp' | wc -l)
[ "$left" -eq 0 ] && pass "Every .tmp file is gone, the decoys survived, and the quote in it's late.tmp didn't trip xargs. That's -print0 and -0 at work."
fail "$left .tmp file(s) are still in cache. Remember that find searches the subfolders too."
