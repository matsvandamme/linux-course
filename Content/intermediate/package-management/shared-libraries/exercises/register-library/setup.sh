set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace shared-libraries
dir=/opt/pm-banner
# Keep an existing installation (setup must be idempotent).
[ -x "$dir/bin/pm-banner" ] && [ -f "$dir/lib/libpmbanner.so.1.0" ] && exit 0
rm -rf "$dir"
install -d "$dir/bin" "$dir/lib"
src=$(mktemp -d)
trap 'rm -rf "$src"' EXIT
cat > "$src/banner.c" <<'C'
#include <stdio.h>
void banner(const char *text) { printf("*** %s ***\n", text); }
C
printf 'void banner(const char *text);\nint main(void) { banner("pm-banner found its library"); return 0; }\n' > "$src/main.c"
# Installed like many third-party libraries: only the real file, named after its full version.
gcc -shared -fPIC -Wl,-soname,libpmbanner.so.1 -o "$dir/lib/libpmbanner.so.1.0" "$src/banner.c"
ln -s "$dir/lib/libpmbanner.so.1.0" "$src/libpmbanner.so"
gcc -o "$dir/bin/pm-banner" "$src/main.c" -L"$src" -lpmbanner
