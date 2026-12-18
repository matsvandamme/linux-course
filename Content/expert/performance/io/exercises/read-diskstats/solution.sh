set -euo pipefail
ws=/home/learner/lessons/io
awk '
    $3 == "vdz" { n++; for (i = 1; i <= 11; i++) v[n, i] = $(i + 3) }
    END {
        dw = v[2, 5] - v[1, 5]
        printf "w_s=%d\nwkb_s=%d\nw_await=%d\nutil=%d\n", dw / 10 + 0.5, (v[2, 7] - v[1, 7]) / 20 + 0.5, (v[2, 8] - v[1, 8]) / dw + 0.5, (v[2, 10] - v[1, 10]) / 100 + 0.5
    }' "$ws/diskstats-before.txt" "$ws/diskstats-after.txt" > "$ws/disk-answer.txt"
