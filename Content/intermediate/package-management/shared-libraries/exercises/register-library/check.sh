set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
bin=/opt/pm-banner/bin/pm-banner

[ -x "$bin" ] || fail "$bin is missing. Use Reset Lesson to reinstall it."
conf=$(grep -lE '^[[:space:]]*/opt/pm-banner/lib/?[[:space:]]*$' /etc/ld.so.conf.d/*.conf 2>/dev/null | awk 'NR == 1')
out=$(runuser -u learner -- env -u LD_LIBRARY_PATH "$bin" 2>&1)
status=$?
if [ "$status" -ne 0 ]; then
    [ -n "$conf" ] && fail "$conf lists /opt/pm-banner/lib, but the cache doesn't know the library yet. Rebuild it with sudo ldconfig."
    fail "pm-banner still can't find libpmbanner.so.1. Add its directory to a file in /etc/ld.so.conf.d and rebuild the cache."
fi
[ -n "$conf" ] || fail "pm-banner runs now, but no file in /etc/ld.so.conf.d lists /opt/pm-banner/lib, so the next ldconfig run will forget it."
pass "$(pretty_path "$conf") registers /opt/pm-banner/lib, and ldconfig created the libpmbanner.so.1 link and cached it."
