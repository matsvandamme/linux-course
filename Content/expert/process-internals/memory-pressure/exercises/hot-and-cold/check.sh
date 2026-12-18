set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/memory-pressure
file=$ws/data.bin
answer=$ws/cache.txt

[ -f "$file" ] || fail "~/lessons/memory-pressure/data.bin is missing. Use Reset Lesson to create it again."
size_bytes=$(stat -c %s "$file")
size_mib=$(( size_bytes >> 20 ))

# How much of the file is in the page cache right now? mincore(2) on a read-only mapping says so.
resident=$(python3 - "$file" <<'PY'
import ctypes, mmap, os, sys
libc = ctypes.CDLL(None, use_errno=True)
libc.mmap.restype = ctypes.c_void_p
libc.mmap.argtypes = [ctypes.c_void_p, ctypes.c_size_t, ctypes.c_int, ctypes.c_int, ctypes.c_int, ctypes.c_long]
libc.munmap.argtypes = [ctypes.c_void_p, ctypes.c_size_t]
libc.mincore.argtypes = [ctypes.c_void_p, ctypes.c_size_t, ctypes.c_void_p]
size = os.path.getsize(sys.argv[1])
pages = (size + mmap.PAGESIZE - 1) // mmap.PAGESIZE
fd = os.open(sys.argv[1], os.O_RDONLY)
addr = libc.mmap(None, size, mmap.PROT_READ, mmap.MAP_SHARED, fd, 0)
vec = (ctypes.c_ubyte * pages)()
rc = libc.mincore(addr, size, vec)
libc.munmap(addr, size)
os.close(fd)
print(-1 if rc else round(100 * sum(v & 1 for v in vec) / pages))
PY
)
[ "$resident" -ge 0 ] 2>/dev/null || fail "Couldn't inspect the page cache. Use Reset Lesson and try again."
if [ "$resident" -lt 90 ]; then
    fail "Only $resident% of data.bin is in the page cache: it's still cold. Read the whole file once so the kernel keeps it in memory."
fi
[ -f "$answer" ] || fail "data.bin is warm now ($resident% cached). Next, write how much the cgroup's file counter grew into ~/lessons/memory-pressure/cache.txt."

got=$(awk -F= '{ k = $1; gsub(/[ \t]/, "", k) } k == "file_growth_mib" { v = $2; gsub(/[^0-9.]/, "", v); print v; exit }' "$answer")
[ -n "$got" ] || fail "cache.txt has no file_growth_mib= line with a number."
if awk -v g="$got" -v s="$size_mib" 'BEGIN { exit !(g >= s * 0.75 && g <= s * 1.4) }'; then
    pass "Right: reading the file grew the cgroup's file counter by about its size, $size_mib MiB. That memory is reclaimable the moment something else needs it."
fi
fail "The page cache holds the file now, but a growth of $got MiB doesn't match data.bin's size. Read memory.stat's file line before and after reading the file, and subtract."
