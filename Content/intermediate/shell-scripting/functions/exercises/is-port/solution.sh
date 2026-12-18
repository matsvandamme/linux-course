set -euo pipefail
# The reference library holds all three functions, so any exercise order works.
cat > /home/learner/lessons/functions/lib.sh <<'SCRIPT'
# lib.sh: a small function library. Load it with: source ~/lessons/functions/lib.sh

# max NUMBER...: print the largest number. Returns 1, printing nothing, without arguments.
max() {
    (( $# > 0 )) || return 1
    local best=$1 n
    shift
    for n in "$@"; do
        if (( n > best )); then
            best=$n
        fi
    done
    echo "$best"
}

# is_port VALUE: succeed when VALUE is a whole number from 1 to 65535. Prints nothing.
is_port() {
    [[ $1 =~ ^[0-9]+$ ]] && (( 10#$1 >= 1 && 10#$1 <= 65535 ))
}

# join_by SEPARATOR ITEM...: print the items joined by SEPARATOR.
join_by() {
    local sep=$1 out="" item
    shift
    if (( $# > 0 )); then
        out=$1
        shift
    fi
    for item in "$@"; do
        out+=$sep$item
    done
    printf "%s\n" "$out"
}
SCRIPT
