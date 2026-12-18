set -euo pipefail
cfg=$(zcat /proc/config.gz)
: > /home/learner/lessons/lsm/built-in.txt
for pair in apparmor:CONFIG_SECURITY_APPARMOR selinux:CONFIG_SECURITY_SELINUX smack:CONFIG_SECURITY_SMACK \
            tomoyo:CONFIG_SECURITY_TOMOYO landlock:CONFIG_SECURITY_LANDLOCK yama:CONFIG_SECURITY_YAMA \
            safesetid:CONFIG_SECURITY_SAFESETID loadpin:CONFIG_SECURITY_LOADPIN lockdown:CONFIG_SECURITY_LOCKDOWN_LSM \
            bpf:CONFIG_BPF_LSM ipe:CONFIG_SECURITY_IPE; do
    if printf '%s\n' "$cfg" | grep -x "${pair#*:}=y" >/dev/null; then echo "${pair%%:*}" >> /home/learner/lessons/lsm/built-in.txt; fi
done
