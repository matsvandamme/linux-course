set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh

installed() {
    case $(dpkg-query -W -f='${db:Status-Abbrev}' "$1" 2>/dev/null) in ii*) return 0 ;; *) return 1 ;; esac
}

installed fortune-mod || fail "fortune-mod isn't installed yet."
installed librecode0 || fail "fortune-mod is there but its dependency librecode0 isn't, which shouldn't happen with apt. Reinstall fortune-mod with apt."
if installed fortunes-min; then
    fail "fortune-mod is installed, but so is its recommendation fortunes-min. Remove fortunes-min and keep fortune-mod."
fi
pass "fortune-mod and its real dependency librecode0 are installed, and the recommended fortunes-min was skipped."
