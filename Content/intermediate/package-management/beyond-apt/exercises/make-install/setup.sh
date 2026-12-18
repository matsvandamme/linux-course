set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace beyond-apt
ws=$LEARNER_HOME/lessons/beyond-apt
record=/var/lib/linuxcourse/beyond-apt-build
# Keep an existing tarball (setup must be idempotent).
if [ -f "$record" ] && [ -f "$ws/rot13-1.0.tar.gz" ]; then
    exit 0
fi
install -d -m 700 /var/lib/linuxcourse
build=$(printf '%04x%04x' $RANDOM $RANDOM)
printf '%s\n' "$build" > "$record"
chmod 600 "$record"

src=$(mktemp -d)
trap 'rm -rf "$src"' EXIT
mkdir "$src/rot13-1.0"
cat > "$src/rot13-1.0/rot13.c" <<C
/* rot13: rotate every letter by 13 places. Applying it twice gives back the original. */
#include <stdio.h>
#include <string.h>

int main(int argc, char *argv[]) {
    if (argc > 1 && strcmp(argv[1], "--version") == 0) {
        puts("rot13 1.0 (build $build)");
        return 0;
    }
    int c;
    while ((c = getchar()) != EOF) {
        if (c >= 'a' && c <= 'z') c = 'a' + (c - 'a' + 13) % 26;
        else if (c >= 'A' && c <= 'Z') c = 'A' + (c - 'A' + 13) % 26;
        putchar(c);
    }
    return 0;
}
C
cat > "$src/rot13-1.0/Makefile" <<'MAKE'
# Where "make install" puts things. Override on the command line: make install PREFIX=/opt/rot13
PREFIX ?= /usr/local
CFLAGS ?= -O2 -Wall

rot13: rot13.c
	$(CC) $(CFLAGS) -o rot13 rot13.c

install: rot13
	install -d $(DESTDIR)$(PREFIX)/bin $(DESTDIR)$(PREFIX)/share/man/man1
	install -m 755 rot13 $(DESTDIR)$(PREFIX)/bin/rot13
	install -m 644 rot13.1 $(DESTDIR)$(PREFIX)/share/man/man1/rot13.1

uninstall:
	rm -f $(DESTDIR)$(PREFIX)/bin/rot13 $(DESTDIR)$(PREFIX)/share/man/man1/rot13.1

clean:
	rm -f rot13

.PHONY: install uninstall clean
MAKE
cat > "$src/rot13-1.0/rot13.1" <<'MAN'
.TH ROT13 1 "" "rot13 1.0" "User Commands"
.SH NAME
rot13 \- rotate letters by 13 places
.SH SYNOPSIS
.B rot13
.RB [ \-\-version ]
.SH DESCRIPTION
.B rot13
copies standard input to standard output, replacing each letter with the one 13 places further along the alphabet.
MAN
cat > "$src/rot13-1.0/README" <<'README'
rot13 1.0
=========

Build:    make
Install:  sudo make install            (installs into /usr/local)
          make install PREFIX=~/.local (installs into your home, no sudo)
Remove:   sudo make uninstall          (use the same PREFIX as for install)
README
tar -C "$src" -czf "$ws/rot13-1.0.tar.gz" --owner=0 --group=0 rot13-1.0
chown learner:learner "$ws/rot13-1.0.tar.gz"
