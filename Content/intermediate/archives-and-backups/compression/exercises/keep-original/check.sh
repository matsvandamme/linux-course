set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/compression

if [ ! -f "$ws/server.log.xz" ]; then
    for ext in gz bz2 zst; do
        [ -f "$ws/server.log.$ext" ] && fail "server.log.$ext is a different format. This exercise wants xz, which makes server.log.xz."
    done
    fail "There's no ~/lessons/compression/server.log.xz yet."
fi
[ -f "$ws/server.log" ] || fail "server.log.xz is there, but server.log itself is gone: xz deletes the original unless you ask it to keep it. Decompress with xz -dk server.log.xz to get both."
xz -t "$ws/server.log.xz" 2>/dev/null || fail "server.log.xz isn't a valid xz file. Remove it and compress server.log again with xz."
xz -dc "$ws/server.log.xz" 2>/dev/null | cmp -s - "$ws/server.log" || fail "server.log.xz doesn't decompress to the same bytes as server.log. Remove it and compress again."
pass "Both files are there, and server.log.xz decompresses to exactly server.log. Try ls -l to compare their sizes."
