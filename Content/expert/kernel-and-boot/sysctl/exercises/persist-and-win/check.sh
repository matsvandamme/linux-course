set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/sysctl
rec=/var/lib/linuxcourse/kb-sysctl-persist

[ -s "$rec" ] || fail "The exercise isn't set up. Use Reset Lesson to start it again."
get() { sed -n "s/^$1=//p" "$rec"; }
vendor=$(get file); vsum=$(get sum); want_vfs=$(get vfs); want_swap=$(get swap)

[ -f "$vendor" ] && [ "$(sha256sum "$vendor" | cut -d' ' -f1)" = "$vsum" ] ||
    fail "The vendor file $vendor was changed or removed. Leave package files alone and override them from /etc/sysctl.d."

ls /etc/sysctl.d/*kb-local.conf >/dev/null 2>&1 ||
    fail "There's no file named like /etc/sysctl.d/NN-kb-local.conf yet (choose the NN yourself)."

# What would the system apply? Ask the real tool. Writes fail in this container, but sysctl still
# prints every "name = value" it tried, in processing order, so the last line per key is the winner.
# (When stdout is a pipe the "* Applying FILE" headers aren't interleaved with those lines, so the
# file names are only used for the hint below.)
out=$(sysctl --system 2>/dev/null)
effective() {  # value of the last assignment of key $1
    printf '%s\n' "$out" | awk -v k="$1" '
        { n = index($0, " = ") }
        n > 0 && substr($0, 1, n - 1) == k { v = substr($0, n + 3); found = 1 }
        END { if (found) print v }'
}
last_setter() {  # the last file, in sorted application order, that has a line for key $1
    local f res=
    while IFS= read -r f; do
        [ -f "$f" ] && grep -Eq "^[[:space:]]*-?$1[[:space:]]*=" "$f" && res=$f
    done < <(printf '%s\n' "$out" | sed -n 's/^\* Applying \(.*\) \.\.\.$/\1/p')
    printf '%s\n' "$res"
}

check_key() {
    local key=$1 want=$2 val src
    val=$(effective "$key")
    if [ -z "$val" ]; then
        fail "Nothing sets $key in your configuration. Write it as \"$key = $want\" in a .conf file in /etc/sysctl.d."
    fi
    if [ "$val" != "$want" ]; then
        src=$(last_setter "$key")
        if [ "$src" = "$vendor" ] && ! grep -Eqs "^[[:space:]]*$key[[:space:]]*=" /etc/sysctl.d/*kb-local.conf; then
            fail "$key still has the vendor's value $val: your kb-local file has no \"$key = $want\" line (check the spelling and the =)."
        fi
        if [ "$src" = "$vendor" ]; then
            fail "$key would end up as $val, because the vendor file wins. Your file's name must sort after ${vendor##*/}."
        fi
        fail "$key would end up as $val, not $want (the last file that mentions it is ${src##*/})."
    fi
}
check_key vm.vfs_cache_pressure "$want_vfs"
check_key vm.swappiness "$want_swap"
pass "sysctl --system would apply both values, with your file last in the sorted order. Files shape the next boot; /proc/sys only holds the state."
