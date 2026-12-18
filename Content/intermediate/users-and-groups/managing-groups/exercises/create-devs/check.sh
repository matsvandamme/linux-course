set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh

getent group devs >/dev/null || fail "There's no group called devs yet."
for u in alice bob; do
    getent passwd "$u" >/dev/null || fail "The account $u is missing. Use Reset Lesson to bring it back."
    own=$(getent group "$u" | cut -d: -f3)
    primary=$(getent passwd "$u" | cut -d: -f4)
    if [ -n "$own" ] && [ "$primary" != "$own" ]; then
        fail "$u's primary group is no longer $u. Put her back with sudo usermod -g $u $u, and add devs as a supplementary group instead."
    fi
done
missing=()
for u in alice bob; do
    id -nG "$u" | tr ' ' '\n' | grep -x devs >/dev/null || missing+=("$u")
done
[ ${#missing[@]} -eq 0 ] && pass "devs exists with alice and bob as members: $(getent group devs | cut -d: -f4)."
[ ${#missing[@]} -eq 2 ] && fail "The group devs exists, but neither alice nor bob is a member yet."
fail "devs exists, but ${missing[*]} isn't a member yet."
