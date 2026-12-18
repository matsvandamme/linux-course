set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/boot-process
rec=/var/lib/linuxcourse/kb-boot-cmdline

[ -s "$rec" ] || fail "The exercise isn't set up. Use Reset Lesson to start it again."
[ -f "$ws/answers.txt" ] || fail "There's no answers.txt in ~/lessons/boot-process yet."

val() {  # value of "key: value" in file $2, whitespace trimmed
    awk -F: -v k="$1" '
        { key=$1; gsub(/^[ \t]+|[ \t]+$/, "", key) }
        key == k { v=substr($0, index($0, ":") + 1); gsub(/^[ \t]+|[ \t]+$/, "", v); found=v }
        END { print found }' "$2"
}

for k in kernel root root-mode init unit; do
    got=$(val "$k" "$ws/answers.txt")
    want=$(val "$k" "$rec")
    [ -n "$got" ] || fail "answers.txt has no \"$k: …\" line."
    if [ "$got" != "$want" ]; then
        case $k in
            kernel)    fail "kernel is wrong. It's the release in the BOOT_IMAGE path, without the /boot/vmlinuz- prefix." ;;
            root)      fail "root is wrong. Write the value of root= as it appears, for example UUID=…" ;;
            root-mode) fail "root-mode is wrong. It's ro or rw, whichever word is on the line." ;;
            init)      fail "init is wrong. Use the value of init=, or the word none when the line has no init=." ;;
            unit)      fail "unit is wrong. Use the value of systemd.unit=, or the word default when it isn't there." ;;
        esac
    fi
done
pass "All five fields match. Anything the boot loader doesn't set falls back to a default: /sbin/init and default.target."
