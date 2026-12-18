set -euo pipefail
builder=$(sed -n 's/^Linux version [^ ]* (\([^)]*\)).*/\1/p' /proc/version)
{
    echo "release=$(uname -r)"
    echo "machine=$(uname -m)"
    echo "builder=$builder"
} > /home/learner/lessons/kernel-and-userspace/kernel.txt
