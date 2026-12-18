set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh

answer=$LEARNER_HOME/lessons/namespaces-intro/net-ns.txt
[ -f "$answer" ] || fail "~/lessons/namespaces-intro/net-ns.txt doesn't exist yet. Create it with the inode number in it."

# PID 1 is the container's first process; every process of the container shares its network namespace.
expected=$(stat -L -c %i /proc/1/ns/net 2>/dev/null) || fail "I couldn't read the container's namespaces just now. Try Check again."
given=$(tr -d '[:space:]' < "$answer")
given=${given#net:[}
given=${given%]}

case $given in
    ''|*[!0-9]*) fail "The file should hold a number (an inode), but it says \"$(head -c 40 "$answer" | head -n 1)\"." ;;
esac
if [ "$given" = "$expected" ]; then
    pass "That's it: every process in this container, yours included, lives in network namespace $expected."
fi
if [ "$given" = "$(stat -L -c %i /proc/1/ns/uts 2>/dev/null)" ]; then
    fail "That's the inode of the UTS namespace. Look at the link called net, not uts."
fi
fail "$given isn't the inode of your network namespace. Compare with the number in brackets in ls -l /proc/self/ns/net."
