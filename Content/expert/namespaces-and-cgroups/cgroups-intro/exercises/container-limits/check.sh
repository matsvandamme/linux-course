set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh

answer=$LEARNER_HOME/lessons/cgroups-intro/limits.txt
[ -f "$answer" ] || fail "~/lessons/cgroups-intro/limits.txt doesn't exist yet."

cg=/sys/fs/cgroup
mem=$(cat "$cg/memory.max" 2>/dev/null)
pids=$(cat "$cg/pids.max" 2>/dev/null)
read -r quota period < "$cg/cpu.max" 2>/dev/null
case $mem$pids$quota in *max*) fail "This container has no limits to read. Reset the lesson so the lab restarts with its limits." ;; esac
want_mib=$(( mem / 1024 / 1024 ))

value() { # print the value of key $1 from the answer file, spaces removed
    grep -E "^[[:space:]]*$1[[:space:]]*=" "$answer" | head -n 1 | cut -d= -f2- | tr -d '[:space:]'
}
got_mem=$(value memory-mib)
got_pids=$(value pids)
got_cpus=$(value cpus)
[ -n "$got_mem" ] || fail "limits.txt needs a line memory-mib=<number>."
[ -n "$got_pids" ] || fail "limits.txt needs a line pids=<number>."
[ -n "$got_cpus" ] || fail "limits.txt needs a line cpus=<number>."
case $got_mem$got_pids in *[!0-9]*) fail "memory-mib and pids should be plain whole numbers." ;; esac

[ "$got_mem" = "$want_mib" ] || fail "memory-mib=$got_mem isn't right. memory.max is in bytes: divide it by 1024 twice."
[ "$got_pids" = "$pids" ] || fail "pids=$got_pids doesn't match what pids.max says."
if awk -v got="$got_cpus" -v q="$quota" -v p="$period" 'BEGIN { d = got - q / p; exit !(d > -0.001 && d < 0.001) }' 2>/dev/null; then
    pass "Right: $want_mib MiB of memory, $pids processes, and $got_cpus CPU: Docker's --memory, --pids-limit and --cpus, as files."
fi
fail "cpus=$got_cpus isn't right. cpu.max says \"$quota $period\": the number of CPUs is quota divided by period."
