set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace network-namespaces
rec=/var/lib/linuxcourse/advanced-networking
install -d -m 700 /var/lib/linuxcourse "$rec"
env=$rec/connect-two.env
if [ ! -s "$env" ]; then
    words=(red blue green amber teal plum)
    i=$(( RANDOM % 6 ))
    j=$(( (i + 1 + RANDOM % 5) % 6 ))
    printf 'NS1=an-ns-%s-%d\nNS2=an-ns-%s-%d\nNET=10.%d.%d\n' \
        "${words[$i]}" "$(( 100 + RANDOM % 900 ))" "${words[$j]}" "$(( 100 + RANDOM % 900 ))" \
        "$(( 20 + RANDOM % 10 ))" "$(( 1 + RANDOM % 250 ))" > "$env"
fi
. "$env"
[ -e "/run/netns/$NS1" ] || ip netns add "$NS1"
[ -e "/run/netns/$NS2" ] || ip netns add "$NS2"
cat > "$WORKSPACE/connect-two.txt" <<PLAN
Connect these two network namespaces with a veth pair.

first namespace:   $NS1   address $NET.1/24
second namespace:  $NS2   address $NET.2/24
PLAN
chown "$LEARNER:$LEARNER" "$WORKSPACE/connect-two.txt"
