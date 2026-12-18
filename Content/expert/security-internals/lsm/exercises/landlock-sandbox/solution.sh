set -euo pipefail
ws=/home/learner/lessons/lsm/landlock
python3 - "$ws/restrict.c" <<'PY'
import sys
p = sys.argv[1]
s = open(p).read()
rights = ("LANDLOCK_ACCESS_FS_WRITE_FILE | LANDLOCK_ACCESS_FS_REMOVE_DIR | LANDLOCK_ACCESS_FS_REMOVE_FILE |\n"
          "        LANDLOCK_ACCESS_FS_MAKE_REG | LANDLOCK_ACCESS_FS_MAKE_DIR")
s = s.replace("uint64_t handled = 0;", "uint64_t handled =\n        " + rights + ";")
s = s.replace("uint64_t allowed = 0;", "uint64_t allowed = handled;")
open(p, "w").write(s)
PY
cd "$ws"
gcc -Wall -o sandbox main.c restrict.c
