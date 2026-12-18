set -euo pipefail
# Unmount everything below the lesson workspace, deepest first, so that the
# workspace can be deleted. Mounts can be stacked, so repeat until none are left.
ws=/home/learner/lessons/mounting
for _ in 1 2 3 4 5 6 7 8; do
    mapfile -t targets < <(awk -v ws="$ws" '{
            t = $5
            gsub(/\\040/, " ", t)
            if (t == ws || index(t, ws "/") == 1) print t
        }' /proc/self/mountinfo | sort -r)
    [ ${#targets[@]} -eq 0 ] && break
    for t in "${targets[@]}"; do
        umount -- "$t" 2>/dev/null || umount -l -- "$t" 2>/dev/null || true
    done
done
