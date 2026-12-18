set -euo pipefail
ws=/home/learner/lessons/seccomp/filter
read -r call err num < <(sudo cat /var/lib/linuxcourse/si-seccomp-task)
# Insert the two instructions at the TODO line: compare, then return the error (skipped on a mismatch).
python3 - "$ws/filter.c" "$call" "$err" <<'PY'
import sys
path, call, err = sys.argv[1:4]
lines = open(path).read().split('\n')
out = []
for line in lines:
    if 'TODO' in line:
        out.append(f'        BPF_JUMP(BPF_JMP | BPF_JEQ | BPF_K, SYS_{call}, 0, 1),')
        out.append(f'        BPF_STMT(BPF_RET | BPF_K, SECCOMP_RET_ERRNO | ({err} & SECCOMP_RET_DATA)),')
    else:
        out.append(line)
open(path, 'w').write('\n'.join(out))
PY
cd "$ws"
gcc -Wall -o sandbox main.c filter.c
