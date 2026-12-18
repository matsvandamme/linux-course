set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh

available=$(locale -a 2>/dev/null)
printf '%s\n' "$available" | grep -Eix 'de_DE\.utf-?8' >/dev/null \
    && pass "de_DE.UTF-8 is compiled and installed. Try LC_TIME=de_DE.UTF-8 date."
printf '%s\n' "$available" | grep -Ei '^de_DE' >/dev/null \
    && fail "A de_DE locale exists, but not the UTF-8 one. Generate de_DE.UTF-8."
grep -Eq '^de_DE\.UTF-8' /etc/locale.gen && fail "de_DE.UTF-8 is selected in /etc/locale.gen, but not compiled yet. Run sudo locale-gen."
fail "locale -a doesn't list de_DE.utf8 yet."
