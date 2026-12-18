set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace container-runtimes
rec=/var/lib/linuxcourse/containers
install -d -m 700 /var/lib/linuxcourse "$rec"
if [ ! -s "$rec/runtimes-uid" ]; then
    echo $(( 2 + RANDOM % 4000 )) > "$rec/runtimes-uid"
    chmod 600 "$rec/runtimes-uid"
fi
k=$(cat "$rec/runtimes-uid")
cat > "$WORKSPACE/mapping.txt" <<EOF
A rootless container for the user learner has this uid_map (inside, outside, count):

    0   1000   1
    1   <the first subordinate uid of learner>   <how many it has>

The subordinate range is the one in /etc/subuid.

1. A process inside the container creates a file as uid $k.
   Which uid owns that file on the host?
2. What is the highest uid inside the container that the mapping covers?

Write the answers into ~/lessons/container-runtimes/mapping-answer.txt, like this:

    host=<number>
    highest=<number>
EOF
chown learner:learner "$WORKSPACE/mapping.txt"
