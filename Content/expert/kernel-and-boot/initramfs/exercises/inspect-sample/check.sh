set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/initramfs
rec=/var/lib/linuxcourse/kb-initramfs-sample

[ -s "$rec" ] || fail "The exercise isn't set up. Use Reset Lesson to start it again."
[ -f "$ws/answers.txt" ] || fail "There's no answers.txt in ~/lessons/initramfs yet."

val() {
    awk -F: -v k="$1" '
        { key=$1; gsub(/^[ \t]+|[ \t]+$/, "", key) }
        key == k { v=substr($0, index($0, ":") + 1); gsub(/^[ \t]+|[ \t]+$/, "", v); found=v }
        END { print found }' "$2"
}
mods() {  # normalised, sorted, one per line: accepts commas or spaces and an optional .ko
    tr ',' ' ' <<< "$1" | tr -s ' ' '\n' | sed 's/\.ko$//' | grep -v '^$' | sort -u
}

comp=$(val compression "$ws/answers.txt")
modules=$(val modules "$ws/answers.txt")
micro=$(val microcode "$ws/answers.txt")
[ -n "$comp" ] || fail "answers.txt has no \"compression: …\" line."
[ -n "$modules" ] || fail "answers.txt has no \"modules: …\" line."
[ -n "$micro" ] || fail "answers.txt has no \"microcode: …\" line."

norm_comp=$(tr 'A-Z' 'a-z' <<< "$comp" | sed 's/^zstandard.*/zstd/; s/^xz .*/xz/; s/^gzip .*/gzip/')
[ "$norm_comp" = "$(val compression "$rec")" ] ||
    fail "compression is wrong. The first part is plain cpio, so look at what follows it: skip its blocks with dd and ask file."
[ "$(mods "$modules")" = "$(mods "$(val modules "$rec")")" ] ||
    fail "The module list isn't right. lsinitramfs shows every file; the modules end in .ko (list names without the extension)."
[ "${micro%.bin}" = "$(val microcode "$rec")" ] ||
    fail "microcode is wrong. It's the name of the file under kernel/x86/microcode/, without .bin."
pass "All three are right. The early cpio and the compressed main archive are separate pieces, and lsinitramfs reads both."
