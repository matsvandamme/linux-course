set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
record=/var/lib/linuxcourse/si-priv-sudo
[ -f "$record" ] || fail "The sudo rules aren't set up. Use Reset Lesson to create them."
tool=$(cat "$record")
getent passwd si-dev >/dev/null && getent passwd si-ops >/dev/null || fail "The users si-dev and si-ops are missing. Use Reset Lesson to bring them back."

visudo -cq >/dev/null 2>&1 || fail "visudo -c reports a syntax error, so sudo may refuse to work for everybody. Fix the file with sudo visudo -f /etc/sudoers.d/si-ops."

dev=$(sudo -l -U si-dev 2>&1)
case $dev in
    *"$tool"*) fail "sudo -l -U si-dev still lists $tool. A program that can run other programs, started as root, is a root shell; allow a single fixed command or nothing at all." ;;
esac

ops=$(sudo -l -U si-ops 2>&1)
case $ops in
    *"/usr/local/bin/si-report"*) ;;
    *) fail "si-ops lost its rule. It still needs to run /usr/local/bin/si-report; only the weaknesses had to go." ;;
esac
spath=$(printf '%s\n' "$ops" | grep -o 'secure_path=[^, ]*' | tail -n 1 | sed -e 's/^secure_path=//' -e 's/\\:/:/g')
[ -n "$spath" ] || fail "sudo -l -U si-ops doesn't show a secure_path any more."
IFS=: read -r -a dirs <<< "$spath"
for d in "${dirs[@]}"; do
    [ -e "$d" ] || continue
    owner=$(stat -L -c %U "$d")
    mode=$(stat -L -c %a "$d")
    [ "$owner" = "root" ] || fail "$d is in the secure_path of si-ops but belongs to $owner."
    if (( 8#$mode & 8#022 )); then fail "$d is in the secure_path of si-ops and is writable by group or others (mode $mode). A program of that name, put there, would run as root."; fi
done

out=$(runuser -u si-ops -- sudo -n /usr/local/bin/si-report 2>&1) || fail "si-ops can't run si-report any more: $(printf '%s' "$out" | head -n 1)"
case $out in *Filesystem*) ;; *) fail "si-report ran, but its output isn't the disk report." ;; esac
pass "si-dev's shell-capable rule is gone, no directory that others can write sits in si-ops's secure_path, and the disk report still works with visudo -c happy."
