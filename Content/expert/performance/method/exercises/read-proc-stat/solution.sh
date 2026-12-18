set -euo pipefail
ws=/home/learner/lessons/method
awk '
    FNR == 1 { file++ }
    $1 == "cpu" { for (i = 1; i <= 8; i++) v[file, i] = $(i + 1) }
    END {
        for (i = 1; i <= 8; i++) { d[i] = v[2, i] - v[1, i]; total += d[i] }
        printf "busy=%d\niowait=%d\nsteal=%d\n", 100 * (total - d[4] - d[5]) / total + 0.5, 100 * d[5] / total + 0.5, 100 * d[8] / total + 0.5
    }' "$ws/stat-before.txt" "$ws/stat-after.txt" > "$ws/answer.txt"
