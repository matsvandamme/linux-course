set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
f=$LEARNER_HOME/lessons/lsm/built-in.txt
cfg=$(zcat /proc/config.gz 2>/dev/null) || cfg=""
[ -n "$cfg" ] || fail "This kernel doesn't expose /proc/config.gz, so the check can't read the build configuration."
[ -f "$f" ] || fail "~/lessons/lsm/built-in.txt doesn't exist yet."

want=""
for pair in apparmor:CONFIG_SECURITY_APPARMOR selinux:CONFIG_SECURITY_SELINUX smack:CONFIG_SECURITY_SMACK \
            tomoyo:CONFIG_SECURITY_TOMOYO landlock:CONFIG_SECURITY_LANDLOCK yama:CONFIG_SECURITY_YAMA \
            safesetid:CONFIG_SECURITY_SAFESETID loadpin:CONFIG_SECURITY_LOADPIN lockdown:CONFIG_SECURITY_LOCKDOWN_LSM \
            bpf:CONFIG_BPF_LSM ipe:CONFIG_SECURITY_IPE; do
    if printf '%s\n' "$cfg" | grep -x "${pair#*:}=y" >/dev/null; then want+="${pair%%:*}"$'\n'; fi
done
want=$(printf '%s' "$want" | sort -u)
got=$(tr '[:upper:]' '[:lower:]' < "$f" | tr ',[:space:]' '\n\n' | awk 'NF' | sort -u)
valid=" apparmor selinux smack tomoyo landlock yama safesetid loadpin lockdown bpf ipe "
for n in $got; do
    case $valid in *" $n "*) ;; *) fail "\"$n\" isn't one of the eleven names in the list. Use the names exactly as in the prompt." ;; esac
done
if [ -z "$got" ]; then fail "built-in.txt is empty. Look for lines that end in =y in /proc/config.gz."; fi
if [ "$got" != "$want" ]; then
    for n in $got; do
        printf '%s\n' "$want" | grep -x "$n" >/dev/null || fail "\"$n\" isn't built into this kernel. A name in the CONFIG_LSM list only says what the kernel would start, if it was compiled in: look for CONFIG_SECURITY_$(printf '%s' "$n" | tr '[:lower:]' '[:upper:]')=y."
    done
    fail "built-in.txt misses at least one LSM that is built in. Check every name of the list against /proc/config.gz."
fi
pass "Matches the build configuration: $(printf '%s' "$want" | tr '\n' ' ')and the capability module, which is always there."
