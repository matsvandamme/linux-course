set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace heredocs
ws=$LEARNER_HOME/lessons/heredocs

# demo/: scripts the lesson shows with cat and then runs.
demo=$ws/demo
install -d -o learner -g learner "$demo"
cat > "$demo/expand.sh" <<'SCRIPT'
#!/bin/bash
name="world"
cat <<EOF
Hello, $name.
You are $(whoami), and 6 * 7 = $((6 * 7)).
A literal dollar sign: \$name
EOF
SCRIPT
cat > "$demo/literal.sh" <<'SCRIPT'
#!/bin/bash
name="world"
cat <<'EOF'
Hello, $name.
You are $(whoami), and 6 * 7 = $((6 * 7)).
A literal dollar sign: \$name
EOF
SCRIPT
# indent.sh needs real tab characters, so build it with printf.
{
    printf '#!/bin/bash\n'
    printf 'if true; then\n'
    printf '\tcat <<-EOF\n'
    printf '\t\tIndented with tabs in the script,\n'
    printf '\t\tbut not in the output.\n'
    printf '\tEOF\n'
    printf 'fi\n'
} > "$demo/indent.sh"
printf '%s\n' carol alice dave bob > "$ws/monday.txt"
printf '%s\n' bob erin alice > "$ws/tuesday.txt"
chown learner:learner "$demo"/*.sh "$ws/monday.txt" "$ws/tuesday.txt"
chmod 755 "$demo"/*.sh

# required.txt and installed.txt: two unsorted package lists with random overlap.
if [ ! -s "$ws/required.txt" ] || [ ! -s "$ws/installed.txt" ]; then
    pool=(curl git htop jq nano nginx rsync tmux tree vim wget zip)
    mapfile -t required < <(printf '%s\n' "${pool[@]}" | shuf -n 8)
    # Between 3 and 5 of the required packages are installed, plus a few unrelated ones.
    mapfile -t installed < <(printf '%s\n' "${required[@]}" | shuf -n $(( RANDOM % 3 + 3 )))
    printf '%s\n' "${required[@]}" > "$ws/required.txt"
    printf '%s\n' "${installed[@]}" bash coreutils sed | shuf > "$ws/installed.txt"
    chown learner:learner "$ws/required.txt" "$ws/installed.txt"
fi
