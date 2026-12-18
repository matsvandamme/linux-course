set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
config=$LEARNER_HOME/.ssh/config

[ -f "$config" ] || fail "There's no ~/.ssh/config yet."
# ssh -G prints the settings ssh would use for a name, without connecting.
if ! settings=$(runuser -u "$LEARNER" -- ssh -G coursepeer </dev/null 2>&1); then
    first=$(printf '%s\n' "$settings" | head -n 1)
    case $first in
        *"Bad owner or permissions"*) fail "ssh refuses ~/.ssh/config because others can write to it. Run chmod 600 ~/.ssh/config." ;;
        *) fail "ssh can't read ~/.ssh/config: $first" ;;
    esac
fi
host=$(printf '%s\n' "$settings" | awk '$1 == "hostname" { print $2; exit }')
user=$(printf '%s\n' "$settings" | awk '$1 == "user" { print $2; exit }')
peer_ip=$(getent hosts peer | awk '{ print $1; exit }')
if [ "$host" = coursepeer ]; then
    fail "ssh doesn't map coursepeer to anything yet. Add a Host coursepeer block with a HostName line."
fi
if [ "$host" != peer ] && [ "$host" != "$peer_ip" ]; then
    fail "coursepeer points to $host. Its HostName should be peer."
fi
[ "$user" = learner ] || fail "coursepeer logs in as $user. Add User learner to the block."
if runuser -u "$LEARNER" -- ssh -o BatchMode=yes -o ConnectTimeout=10 coursepeer true </dev/null >/dev/null 2>&1; then
    pass "ssh coursepeer works: the alias supplies the host name and user, and your key does the rest."
fi
fail "The coursepeer block looks right, but the key login fails. Finish the key-login exercise first, then try ssh coursepeer."
