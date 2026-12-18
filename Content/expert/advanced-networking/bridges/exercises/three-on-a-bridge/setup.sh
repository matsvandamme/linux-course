set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace bridges
rec=/var/lib/linuxcourse/advanced-networking
install -d -m 700 /var/lib/linuxcourse "$rec"
env=$rec/three-on-a-bridge.env
if [ ! -s "$env" ]; then
    words=(red blue green amber teal plum)
    i=$(( RANDOM % 6 ))
    printf 'NS1=an-b3-%s-%d\nNS2=an-b3-%s-%d\nNS3=an-b3-%s-%d\nNET=10.%d.%d\n' \
        "${words[$i]}" "$(( 100 + RANDOM % 900 ))" "${words[$(( (i + 2) % 6 ))]}" "$(( 100 + RANDOM % 900 ))" \
        "${words[$(( (i + 4) % 6 ))]}" "$(( 100 + RANDOM % 900 ))" \
        "$(( 40 + RANDOM % 10 ))" "$(( 1 + RANDOM % 250 ))" > "$env"
fi
. "$env"
for ns in "$NS1" "$NS2" "$NS3"; do
    [ -e "/run/netns/$ns" ] || ip netns add "$ns"
done
cat > "$WORKSPACE/three-on-a-bridge.txt" <<PLAN
Put these three namespaces on one network with a Linux bridge.

first namespace:   $NS1   address $NET.1/24
second namespace:  $NS2   address $NET.2/24
third namespace:   $NS3   address $NET.3/24
PLAN
chown "$LEARNER:$LEARNER" "$WORKSPACE/three-on-a-bridge.txt"
