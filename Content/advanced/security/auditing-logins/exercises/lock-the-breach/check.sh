set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
record=/var/lib/linuxcourse/security-auditing-breach
[ -f "$record" ] || fail "The login events aren't set up. Use Reset Lesson to generate them."
victim=$(cat "$record")
today=$(( $(date +%s) / 86400 ))

locked() {  # password locked, or account expired
    local f
    IFS=: read -r -a f < <(getent shadow "$1")
    [[ ${f[1]:-} == '!'* ]] && return 0
    [ -n "${f[7]:-}" ] && [ "${f[7]}" -le "$today" ] && return 0
    return 1
}
for u in sec-dana sec-eli sec-finn; do
    getent passwd "$u" >/dev/null || fail "$u was deleted. Lock accounts during an investigation; deleting destroys evidence. Use Reset Lesson to start over."
done
for u in sec-dana sec-eli sec-finn; do
    [ "$u" = "$victim" ] && continue
    locked "$u" && fail "$u is locked, but its logins were normal: failed guesses alone don't mean a break-in. Unlock it with sudo usermod -U $u (and sudo chage -E -1 $u if you expired it)."
done
locked "$victim" || fail "The compromised account can still log in. Find the account with failed passwords followed by an Accepted one from the same address."
pass "$victim is locked: guessed from 127.0.0.66 after several failures. Next steps on a real system would be its sessions, keys and files."
