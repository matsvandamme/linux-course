set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace regex-basics
ws=$LEARNER_HOME/lessons/regex-basics

# Small fixed files for the lesson's examples.
printf '%s\n' colour color colr coloour col.r > "$ws/spellings.txt"
printf '%s\n' '# stock list' 'ID-1042 widget 12.50' 'id-77 gadget 3' '' 'ID-2001 sprocket 0.75' 'Total: $15.25' > "$ws/stock.txt"
printf '%s\n' 'café' 'Zoë' 'Ghent' > "$ws/places.txt"
printf '%s\n' '<b>bold</b> and <i>italic</i>' > "$ws/tags.html"
printf '%s\n' 'Paris in the the spring' 'this is fine' 'a clean line' 'I said no no' > "$ws/notes.txt"
chown learner:learner "$ws"/spellings.txt "$ws"/stock.txt "$ws"/places.txt "$ws"/tags.html "$ws"/notes.txt

# The exercise input: random product codes, valid and not. A pristine copy stays root-only.
store=/var/lib/linuxcourse/text-processing
orig=$store/regex-basics-codes.txt
install -d -m 700 "$store"
if [ ! -s "$orig" ]; then
    letters=ABCDEFGHJKLMNPRSTUVWXYZ
    L() { printf '%s' "${letters:$(( RANDOM % ${#letters} )):1}"; }
    D() { printf '%04d' $(( RANDOM % 10000 )); }
    {
        for _ in 1 2 3 4 5 6 7 8; do printf '%s%s-%s\n' "$(L)" "$(L)" "$(D)"; done
        printf '%s%s-%s\n' "$(L | tr 'A-Z' 'a-z')" "$(L | tr 'A-Z' 'a-z')" "$(D)"   # lower case
        printf '%s%s-%03d\n' "$(L)" "$(L)" $(( RANDOM % 1000 ))                    # three digits
        printf '%s%s-%s%d\n' "$(L)" "$(L)" "$(D)" $(( RANDOM % 10 ))               # five digits
        printf '%s%s%s-%s\n' "$(L)" "$(L)" "$(L)" "$(D)"                           # three letters
        printf '%s%d-%s\n' "$(L)" $(( RANDOM % 10 )) "$(D)"                        # digit as letter
        printf '%s%s_%s\n' "$(L)" "$(L)" "$(D)"                                    # underscore
        printf 'order %s%s-%s shipped\n' "$(L)" "$(L)" "$(D)"                      # inside a sentence
        printf '%s%s-%s-%s\n' "$(L)" "$(L)" "$(D)" "$(D)"                          # too long
        printf '%s%s %s\n' "$(L)" "$(L)" "$(D)"                                    # space, no dash
    } | shuf > "$orig"
    chmod 600 "$orig"
fi
if [ ! -f "$ws/codes.txt" ]; then
    install -m 644 -o learner -g learner "$orig" "$ws/codes.txt"
fi
