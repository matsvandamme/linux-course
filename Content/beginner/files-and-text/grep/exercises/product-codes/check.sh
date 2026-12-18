set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/grep
file=$ws/codes.txt

[ -f "$file" ] || fail "codes.txt is missing. Use Reset Lesson to bring it back."
count() { grep -c "$1" "$file"; }
want=$(count '^[A-Z][A-Z][A-Z]-[0-9][0-9][0-9][0-9]$')
[ -e "$ws/valid-$want" ] && pass "$want valid codes. The ^ and \$ anchors are what kept out the four-letter and five-digit near misses."

other=$(find "$ws" -maxdepth 1 -name 'valid-*' -printf '%f\n' 2>/dev/null | head -n 1)
if [ -n "$other" ]; then
    got=${other#valid-}
    no_start=$(count '[A-Z][A-Z][A-Z]-[0-9][0-9][0-9][0-9]$')
    no_end=$(count '^[A-Z][A-Z][A-Z]-[0-9][0-9][0-9][0-9]')
    neither=$(count '[A-Z][A-Z][A-Z]-[0-9][0-9][0-9][0-9]')
    any_case=$(grep -ci '^[A-Z][A-Z][A-Z]-[0-9][0-9][0-9][0-9]$' "$file")
    [ "$got" = "$neither" ] && fail "$got includes codes with an extra letter in front or an extra digit at the end. Anchor the pattern at both ends with ^ and \$."
    [ "$got" = "$no_start" ] && fail "$got includes codes with a fourth letter in front. Start the pattern with ^."
    [ "$got" = "$no_end" ] && fail "$got includes codes with a fifth digit. End the pattern with \$."
    [ "$got" = "$any_case" ] && fail "$got includes lower-case codes. Leave out -i: only capital letters are valid."
    fail "$got isn't the number of valid codes. Build the pattern piece by piece and count with grep -c, then rm $other."
fi
fail "There's no valid-N file in ~/lessons/grep yet."
