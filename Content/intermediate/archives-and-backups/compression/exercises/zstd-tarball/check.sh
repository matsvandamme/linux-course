set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/compression
a=$ws/photos.tar.zst

[ -f "$a" ] || fail "There's no ~/lessons/compression/photos.tar.zst yet."
kind=$(file -b "$a")
case $kind in
    Zstandard*) ;;
    gzip*|XZ*|bzip2*) fail "photos.tar.zst is really ${kind%% *} data. The name alone doesn't choose the compressor: use --zstd, or -a so tar reads the suffix." ;;
    *tar\ archive*) fail "photos.tar.zst is a plain, uncompressed tar archive. Add --zstd, or -a so tar picks the compressor from the suffix." ;;
    *) fail "photos.tar.zst isn't a zstd-compressed tar archive (file says: $kind)." ;;
esac
list=$(tar --zstd -tf "$a" 2>/dev/null) || fail "photos.tar.zst is zstd data, but there's no tar archive inside. Create it with tar, not zstd alone."
files=$(grep -v '/$' <<<"$list" | sort | tr '\n' ' ')
expected="photos/2025/beach.jpg photos/2025/mountain.jpg photos/2026/city.jpg photos/index.txt "
[ "$files" = "$expected" ] && pass "A zstd-compressed tar archive of photos. tar -tf reads it without --zstd, because tar recognises the format on its own."
fail "The archive holds: ${files% }. It should hold the photos folder, with names starting photos/. Create it from ~/lessons/compression."
