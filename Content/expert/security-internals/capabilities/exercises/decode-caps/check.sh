set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/capabilities

pid=$(pgrep -x si-holder | awk 'NR == 1')
[ -n "$pid" ] || fail "The si-holder process isn't running any more. Use Reset Lesson to start it again."

# Decode a hex mask into sorted capability names without the cap_ prefix.
decode() { capsh --decode="$1" | sed 's/^[^=]*=//' | tr ',' '\n' | sed 's/^cap_//' | awk 'NF' | sort -u; }
# Turn the learner's file into the same shape: split on commas and blanks, drop "0x...=" and "cap_", lower-case.
normalise() {
    tr '[:upper:]' '[:lower:]' < "$1" | tr ',[:space:]' '\n\n' | sed -e 's/^[^=]*=//' -e 's/^cap_//' | awk 'NF' | sort -u
}
field() { awk -v k="$1:" '$1 == k { print $2 }' "/proc/$pid/status"; }

for pair in "effective.txt:CapEff:effective" "bounding.txt:CapBnd:bounding"; do
    file=${pair%%:*}; rest=${pair#*:}; key=${rest%%:*}; label=${rest#*:}
    [ -f "$ws/$file" ] || fail "~/lessons/capabilities/$file doesn't exist yet. It should list the $label capabilities of si-holder."
    want=$(decode "$(field "$key")")
    got=$(normalise "$ws/$file")
    if [ "$want" != "$got" ]; then
        if [ -z "$got" ]; then fail "~/lessons/capabilities/$file is empty. Decode $key from /proc/$pid/status with capsh --decode."; fi
        fail "The names in ~/lessons/capabilities/$file don't match the $label set of the process. Decode the $key line again, character by character."
    fi
done
pass "Both sets match. The bounding set is the ceiling and the effective set is what the kernel checks, which is why the two differ."
