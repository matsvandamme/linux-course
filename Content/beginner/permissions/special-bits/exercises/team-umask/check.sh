set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/special-bits
record=/var/lib/linuxcourse/special-bits-umask

[ -f "$record" ] && [ -f "$ws/policy.txt" ] || fail "The team policy is missing. Use Reset Lesson to create it."
mask=$(cat "$record")
want_file=$(printf '%o' $(( 0666 & ~0$mask )))
want_dir=$(printf '%o' $(( 0777 & ~0$mask )))

[ -e "$ws/report.txt" ] || fail "There's no report.txt in ~/lessons/special-bits yet."
[ -d "$ws/drafts" ] || fail "There's no drafts directory in ~/lessons/special-bits yet."
file_mode=$(stat -c %a "$ws/report.txt")
dir_mode=$(stat -c %a "$ws/drafts")
[ "$file_mode" = "$want_file" ] || fail "report.txt is $file_mode, not what umask $mask gives. Was it created before you set the umask? Remove it and create it again."
[ "$dir_mode" = "$want_dir" ] || fail "drafts is $dir_mode, not what umask $mask gives. Was it created before you set the umask? Remove it with rmdir and create it again."

terminal_is_open || fail "The modes are right, but your terminal isn't connected, so its umask can't be checked. Start the environment and set the umask again."
for pid in $(terminal_shell_pids); do
    now=$(awk '/^Umask:/ { print $2 }' "/proc/$pid/status" 2>/dev/null)
    [ "$now" = "0$mask" ] && pass "report.txt is $want_file and drafts is $want_dir, straight from umask $mask. No chmod needed."
done
fail "The modes are right, but your terminal's umask isn't $mask. Did you use chmod? Set the umask with umask $mask, then create both again."
