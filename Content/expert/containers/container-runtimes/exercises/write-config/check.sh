set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh

rec=/var/lib/linuxcourse/containers/runtimes-config
[ -f "$rec" ] || fail "The exercise isn't set up. Use Reset Lesson to prepare it."
get() { sed -n "s/^$1=//p" "$rec"; }
host=$(get hostname); mem=$(get memory_mib); pids=$(get pids); sleepn=$(get sleep); caps=$(get caps)
bundle=$LEARNER_HOME/lessons/container-runtimes/bundle
cfg=$bundle/config.json

[ -f "$cfg" ] || fail "There's no config.json in ~/lessons/container-runtimes/bundle yet. Create it next to the rootfs folder."
jq empty "$cfg" >/dev/null 2>&1 || fail "config.json isn't valid JSON. Run jq . on it to find the typo."
q() { jq -e "$@" "$cfg" >/dev/null 2>&1; }

q '.ociVersion | type == "string" and test("^[0-9]+\\.[0-9]+\\.[0-9]+([-+].*)?$")' || fail "ociVersion is missing or isn't a semantic version such as \"1.0.2\"."
q '.root.path | type == "string"' || fail "root.path is missing. It names the root filesystem, relative to the bundle: \"rootfs\"."
[ -d "$bundle/$(jq -r '.root.path' "$cfg")" ] || fail "root.path says \"$(jq -r '.root.path' "$cfg")\", but the bundle has no such directory."
q '.root.readonly == true' || fail "The task wants a read-only root filesystem: root.readonly must be true."
q '.process.cwd | type == "string" and startswith("/")' || fail "process.cwd must be an absolute path such as \"/\"."
q '.process.user.uid == 0 and .process.user.gid == 0 and (.process.user.uid | type == "number")' || fail "process.user needs numeric uid and gid, both 0 for this task. User names don't belong in this file."
q '.process.noNewPrivileges == true' || fail "process.noNewPrivileges must be true."
q --arg n "$sleepn" '.process.args == ["/bin/sleep", $n]' || fail "process.args should be the list [\"/bin/sleep\", \"$sleepn\"]: the program and its arguments as separate strings."
q --arg h "$host" '.hostname == $h' || fail "hostname should be $host (see task.txt)."

want=$(tr ',' '\n' <<< "$caps" | sort | paste -sd, -)
for set in bounding effective permitted; do
    got=$(jq -r --arg s "$set" '.process.capabilities[$s] // [] | map(tostring) | sort | join(",")' "$cfg" 2>/dev/null)
    [ "$got" = "$want" ] || fail "process.capabilities.$set is \"${got:-missing}\", but task.txt asks for exactly: ${caps//,/, }. Capability names are written in capitals, like CAP_KILL."
done

q '[.mounts[]? | select(.destination == "/proc" and .type == "proc")] | length >= 1' || fail "There's no mount for /proc. Add one with \"destination\": \"/proc\" and \"type\": \"proc\"."

types=$(jq -r '[.linux.namespaces[]?.type] | join(" ")' "$cfg" 2>/dev/null)
for bad in net mnt; do
    case " $types " in *" $bad "*) fail "\"$bad\" is the kernel's name. In config.json the namespace types are spelled network and mount." ;; esac
done
for t in pid network mount ipc uts; do
    case " $types " in *" $t "*) ;; *) fail "linux.namespaces lacks the type \"$t\". The task wants pid, network, mount, ipc and uts." ;; esac
done
dups=$(tr ' ' '\n' <<< "$types" | sort | uniq -d | head -n 1)
[ -z "$dups" ] || fail "linux.namespaces lists \"$dups\" twice, which a runtime must reject."

q --argjson m "$(( mem * 1048576 ))" '.linux.resources.memory.limit == $m' || fail "linux.resources.memory.limit must be $mem MiB written in bytes ($(( mem * 1048576 ))), as a number."
q --argjson p "$pids" '.linux.resources.pids.limit == $p' || fail "linux.resources.pids.limit must be the number $pids."
pass "A valid runtime config for this bundle: $host, $mem MiB, $pids processes, only ${caps//,/, }, in five new namespaces. A runtime such as runc could start it."
