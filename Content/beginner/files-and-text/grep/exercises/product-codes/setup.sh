set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace grep
ws=$LEARNER_HOME/lessons/grep

# A product list: valid codes are three capital letters, a dash and four digits,
# alone on their line. The near misses only match a careless pattern.
if [ ! -f "$ws/codes.txt" ]; then
    letters=ABCDEFGHJKLMNPRSTUVWXYZ
    L() { printf '%s' "${letters:RANDOM % 23:1}"; }
    D() { printf '%s' $(( RANDOM % 10 )); }
    for n in $(seq 1 150); do
        code="$(L)$(L)$(L)-$(D)$(D)$(D)$(D)"
        case $(( RANDOM % 8 )) in
            0) echo "${code,,}" ;;                # lower case
            1) echo "${code%?}" ;;                # only three digits
            2) echo "${code}$(D)" ;;              # five digits
            3) echo "X${code}" ;;                 # four letters
            4) echo "${code/-/ }" ;;              # space instead of dash
            *) echo "$code" ;;                    # valid
        esac
    done > "$ws/codes.txt"
    chown learner:learner "$ws/codes.txt"
fi
