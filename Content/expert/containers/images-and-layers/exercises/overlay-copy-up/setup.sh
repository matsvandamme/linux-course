set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace images-and-layers
rec=/var/lib/linuxcourse/containers
install -d -m 700 /var/lib/linuxcourse "$rec"
if [ ! -s "$rec/images-overlay" ]; then
    n=$(( 100 + RANDOM % 900 ))
    printf 'edit=ct-%s.conf\nremove=ct-%s.log\nkeep=ct-%s.txt\nmark=edited-%s\n' "$n" "$(( n + 1 ))" "$(( n + 2 ))" "$(od -An -N4 -tx1 /dev/urandom | tr -d ' \n')" > "$rec/images-overlay"
    chmod 600 "$rec/images-overlay"
fi
edit=$(sed -n 's/^edit=//p' "$rec/images-overlay")
remove=$(sed -n 's/^remove=//p' "$rec/images-overlay")
keep=$(sed -n 's/^keep=//p' "$rec/images-overlay")
base=$WORKSPACE/layers/base
if [ ! -d "$base" ]; then
    mkdir -p "$base"
    printf 'setting=original\n' > "$base/$edit"
    printf 'old log line\n' > "$base/$remove"
    printf 'stays untouched\n' > "$base/$keep"
    chown -R learner:learner "$WORKSPACE/layers"
fi
install -o learner -g learner -m 644 /dev/null "$WORKSPACE/overlay-task.txt"
cat > "$WORKSPACE/overlay-task.txt" <<EOF
lower layer (read-only): $base
edit (append a line):    $edit   -> add the line: $(sed -n 's/^mark=//p' "$rec/images-overlay")
remove:                  $remove
leave alone:             $keep
EOF
