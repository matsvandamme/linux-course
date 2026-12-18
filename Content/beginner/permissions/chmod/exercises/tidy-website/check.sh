set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
site=$LEARNER_HOME/lessons/chmod/website

[ -d "$site" ] || fail "The website folder is missing. Use Reset Lesson to put it back."
[ "$(find "$site" -type f | wc -l)" -eq 5 ] || fail "Some of the website's files are missing. Use Reset Lesson to put them back."

bad_dir=$(find "$site" -type d ! -perm 755 -printf '%m %P\n' | head -n 1)
bad_file=$(find "$site" -type f ! -perm 644 -printf '%m %P\n' | head -n 1)
exec_files=$(find "$site" -type f -perm /111 | wc -l)

[ -z "$bad_dir" ] && [ -z "$bad_file" ] && pass "Every directory is 755 and every file is 644. That's what a web server expects."
[ "$exec_files" -gt 0 ] && fail "$exec_files file(s) are executable now. Web pages shouldn't be: directories need x, files don't. Capital X can tell them apart."
if [ -n "$bad_dir" ]; then
    set -- $bad_dir
    fail "The directory ${2:-website} is $1, not 755."
fi
set -- $bad_file
fail "The file $2 is $1, not 644."
