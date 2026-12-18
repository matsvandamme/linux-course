set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
file=/etc/default/locale

lang=$(sed -n -E 's/^[[:space:]]*(export[[:space:]]+)?LANG=["'\'']?([^"'\'' ]*)["'\'']?[[:space:]]*$/\2/p' "$file" 2>/dev/null | tail -n 1)
[ -n "$lang" ] || fail "$file doesn't set LANG. Use update-locale or localectl to set it."
case $lang in
    en_GB.UTF-8|en_GB.utf8) ;;
    *) fail "The system LANG is $lang, not en_GB.UTF-8." ;;
esac
locale -a 2>/dev/null | grep -Eix 'en_GB\.utf-?8' >/dev/null \
    || fail "LANG is en_GB.UTF-8 in $file, but that locale isn't generated, so programs would fall back to C. Run sudo locale-gen en_GB.UTF-8."
pass "New logins get LANG=en_GB.UTF-8 from $file through PAM. Your current terminal keeps the environment it started with."
