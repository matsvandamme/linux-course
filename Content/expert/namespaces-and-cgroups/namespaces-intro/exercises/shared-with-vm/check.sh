set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh

answer=$LEARNER_HOME/lessons/namespaces-intro/shared.txt
[ -f "$answer" ] || fail "~/lessons/namespaces-intro/shared.txt doesn't exist yet. Write the namespace type into it."

# The kernel's own initial namespaces have the fixed inode numbers 4026531832 to 4026531839.
expected=
for link in /proc/1/ns/*; do
    name=$(basename "$link")
    case $name in *_for_children) continue ;; esac
    inode=$(stat -L -c %i "$link" 2>/dev/null) || continue
    if [ "$inode" -ge 4026531830 ] && [ "$inode" -le 4026531845 ]; then
        expected="$expected $name"
    fi
done
expected=$(printf '%s\n' $expected | sort | tr '\n' ' ' | sed 's/ $//')
[ -n "$expected" ] || fail "Odd: every namespace of this container is private. Ask for a review of this exercise."

given=$(tr -s '[:space:],' '\n' < "$answer" | grep -v '^$' | sort | tr '\n' ' ' | sed 's/ $//')
[ -n "$given" ] || fail "shared.txt is empty. Write a namespace type such as uts or net into it."
if [ "$given" = "$expected" ]; then
    pass "Yes: your container shares the VM's $expected namespace. The others were created for it."
fi
fail "\"$given\" isn't it. Look for the one inode in ls -l /proc/self/ns that starts with 4026531."
