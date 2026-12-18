set -euo pipefail
cat >> /home/learner/.bash_aliases <<'FUNC'
# Make a directory, with any missing parents, and move into it.
mkcd() {
    mkdir -p -- "$1" && cd -- "$1"
}
FUNC
