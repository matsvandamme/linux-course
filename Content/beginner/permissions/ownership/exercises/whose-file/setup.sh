set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace ownership

ws=$LEARNER_HOME/lessons/ownership
file=$ws/mystery.txt
record=/var/lib/linuxcourse/ownership-mystery
install -d -o learner -g learner "$ws/answer"

# Keep the current puzzle if it's intact (setup must be idempotent).
if [ -f "$record" ] && [ -f "$file" ] && [ "$(stat -c '%U %G' "$file")" = "$(cat "$record")" ]; then
    exit 0
fi

# A random system account and a random, different system group.
owners=(daemon bin sys games man lp mail news uucp proxy www-data backup list irc nobody)
groups=(adm tty disk lp mail news uucp man proxy kmem dialout cdrom floppy tape audio video plugdev staff users)
owner=${owners[$(( RANDOM % ${#owners[@]} ))]}
group=${groups[$(( RANDOM % ${#groups[@]} ))]}
while [ "$group" = "$owner" ]; do group=${groups[$(( RANDOM % ${#groups[@]} ))]}; done

echo "Whose file is this?" > "$file"
chown "$owner:$group" "$file"
chmod 644 "$file"

install -d -m 700 /var/lib/linuxcourse
printf '%s %s\n' "$owner" "$group" > "$record"
chmod 600 "$record"
