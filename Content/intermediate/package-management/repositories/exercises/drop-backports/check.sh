set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh

if ! apt-get indextargets >/dev/null 2>&1; then
    fail "apt can't read its sources any more. Run apt-cache policy to see the error, then fix the file."
fi
# The suites apt will use: Suites of every enabled deb822 stanza, plus one-line "deb" entries.
suites=$(
    for f in /etc/apt/sources.list /etc/apt/sources.list.d/*.list; do
        [ -f "$f" ] && awk '$1 == "deb" {
            line = $0; sub(/\[[^]]*\]/, "", line)
            n = split(line, w, /[ \t]+/); k = 0
            for (i = 1; i <= n; i++) if (w[i] != "" && ++k == 3) print w[i]
        }' "$f"
    done
    for f in /etc/apt/sources.list.d/*.sources; do
        [ -f "$f" ] && awk 'BEGIN { RS = "" }
            {
                enabled = 1; s = ""
                n = split($0, lines, "\n")
                for (i = 1; i <= n; i++) {
                    if (lines[i] ~ /^#/) continue
                    if (tolower(lines[i]) ~ /^enabled:[ \t]*no/) enabled = 0
                    if (tolower(lines[i]) ~ /^suites:/) s = substr(lines[i], 8)
                }
                if (enabled) { m = split(s, w, /[ \t]+/); for (j = 1; j <= m; j++) if (w[j] != "") print w[j] }
            }' "$f"
    done
)
has() { printf '%s\n' "$suites" | awk -v s="$1" '$0 == s { found = 1 } END { exit !found }'; }

has noble-backports && fail "noble-backports is still enabled. Remove it from the Suites line in /etc/apt/sources.list.d/ubuntu.sources."
missing=()
for s in noble noble-updates noble-security; do has "$s" || missing+=("$s"); done
[ ${#missing[@]} -gt 0 ] && fail "Backports are gone, but so is ${missing[*]}. Keep the other suites: only noble-backports should go."
pass "Backports are off. Run sudo apt update to make apt forget its backports index too."
