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

# token.txt: a random value the learner's config must include.
if [ ! -s "$ws/token.txt" ]; then
    token=$(od -An -N8 -tx1 /dev/urandom | tr -d ' \n')
    printf '%s\n' "$token" > "$ws/token.txt"
    chown learner:learner "$ws/token.txt"
fi
