set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
file=$LEARNER_HOME/lessons/vim-essentials/playlist.txt

[ -f "$file" ] || fail "playlist.txt is missing. Use Reset Lesson to get it back."
want='1. Morning Coffee
2. Rainy Harbour
3. Neon Streets
4. Slow Train Home
5. Last Light'
have=$(cat "$file")
[ "$have" = "$want" ] && pass "Adverts gone and the songs in order. dd cuts, p and P put: deleting in vim is really cutting."

adverts=$(grep -c '^ADVERT' "$file")
[ "$adverts" -gt 0 ] && fail "playlist.txt still has $adverts ADVERT line(s). Put the cursor on one and press dd, then save."
morning=$(grep -c 'Morning Coffee' "$file")
[ "$morning" -eq 0 ] && fail "1. Morning Coffee has gone missing. It's still in vim's register if vim is open: go to the top with gg and press P. Otherwise press u to undo."
[ "$morning" -gt 1 ] && fail "1. Morning Coffee is in the file $morning times. Delete the extra copy with dd."
first=$(head -n 1 "$file")
[ "$first" != '1. Morning Coffee' ] && fail "The adverts are gone, but 1. Morning Coffee isn't the first line yet. Cut it with dd, go to the top with gg and put it above with P."
fail "Almost: the playlist doesn't match exactly. Compare each line with the exercise, and use u to undo stray changes."
