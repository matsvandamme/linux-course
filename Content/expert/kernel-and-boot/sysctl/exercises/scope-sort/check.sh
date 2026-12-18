set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/sysctl
rec=/var/lib/linuxcourse/kb-sysctl-scope

[ -s "$rec" ] || fail "The exercise isn't set up. Use Reset Lesson to start it again."
[ -f "$ws/namespaced.txt" ] || fail "There's no namespaced.txt in ~/lessons/sysctl yet."

canon() { sed 's#/#.#g; s/^[[:space:]]*//; s/[[:space:]]*$//' | grep -v '^$' | sort -u; }
want=$(canon < "$rec")
got=$(canon < "$ws/namespaced.txt")

[ -n "$got" ] || fail "namespaced.txt is empty. List the parameters from sort-me.txt that have their own value per namespace."
[ "$got" = "$want" ] && pass "Right: those three belong to a UTS, IPC or network namespace, so a container can own its value."

extra=$(comm -13 <(printf '%s\n' "$want") <(printf '%s\n' "$got"))
lack=$(comm -23 <(printf '%s\n' "$want") <(printf '%s\n' "$got"))
if [ -n "$extra" ]; then
    first=$(printf '%s\n' "$extra" | head -n 1)
    if grep -qxF "$first" <(canon < "$ws/sort-me.txt"); then
        fail "$first is global: one value for the whole kernel, shared by every container. Keep only the namespaced ones."
    fi
    fail "namespaced.txt lists a name that isn't in sort-me.txt. Copy names exactly as they appear."
fi
fail "Not all of them yet: $(printf '%s\n' "$lack" | wc -l) namespaced parameter(s) are still missing. Think of UTS names, IPC limits and net.*."
