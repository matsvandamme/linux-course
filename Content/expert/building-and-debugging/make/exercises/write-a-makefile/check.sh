set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
dir=$LEARNER_HOME/lessons/make/calc
srcs="main ops util greeting"

[ -f "$dir/Makefile" ] || [ -f "$dir/makefile" ] || fail "There's no Makefile in ~/lessons/make/calc yet."
for f in main.c ops.c util.c greeting.c ops.h util.h types.h; do
    [ -f "$dir/$f" ] || fail "$f is missing from ~/lessons/make/calc. Use Reset Lesson to restore the sources."
done

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cp "$dir"/*.c "$dir"/*.h "$tmp/"
cp "$dir/Makefile" "$tmp/Makefile" 2>/dev/null || cp "$dir/makefile" "$tmp/makefile"
chown -R learner:learner "$tmp"
chmod 755 "$tmp"
inlearner() { (cd "$tmp" && runuser -u learner -- "$@"); }
old() { # make every file look two hours old
    (cd "$tmp" && runuser -u learner -- bash -c 'touch -d "2 hours ago" -- *') 
}
rebuilt() { # print the objects (and calc) modified in the last hour
    (cd "$tmp" && find . -maxdepth 1 \( -name '*.o' -o -name calc \) -newermt '1 hour ago' -printf '%f\n' | sort | tr '\n' ' ')
}

# Reference output from a plain compile.
ref=$(mktemp -d); chown learner:learner "$ref"
runuser -u learner -- gcc -o "$ref/ref" "$tmp"/main.c "$tmp"/ops.c "$tmp"/util.c "$tmp"/greeting.c || fail "The sources don't compile. Only the Makefile is yours to write."
want=$(runuser -u learner -- "$ref/ref"); rm -rf "$ref"

# 1. The default target builds calc, with one object per source file.
out=$(inlearner timeout 50 make 2>&1)
[ $? -eq 0 ] || fail "make fails: $(printf '%s\n' "$out" | grep -E '\*\*\*|error' | head -n 1)"
[ -x "$tmp/calc" ] || fail "make ran, but its default (first) target doesn't build ./calc."
for s in $srcs; do
    [ -f "$tmp/$s.o" ] || fail "There's no $s.o next to $s.c. Compile every .c file into a .o with the same name, in the same folder."
done
got=$(inlearner ./calc 2>&1)
[ "$got" = "$want" ] || fail "calc runs but its output is wrong."

# 2. Nothing to do: nothing is rebuilt.
old
inlearner make >/dev/null 2>&1
r=$(rebuilt)
[ -z "$r" ] || fail "A second make with no changes still rebuilt: $r. The targets should be files, so make can see they're up to date."

# 3. Touch one file at a time; exactly the dependants rebuild.
headers=(types.h ops.h util.h)
pick_h=${headers[$((RANDOM % 3))]}
pick_c=$(printf '%s\n' $srcs | awk -v r=$RANDOM 'BEGIN { srand(r) } { a[NR] = $0 } END { print a[1 + int(rand() * NR)] }').c
for touched in types.h "$pick_h" "$pick_c"; do
    old
    inlearner touch "$touched"
    inlearner timeout 50 make >/dev/null 2>&1
    # Expected: every source whose preprocessor dependencies mention the touched file.
    want_set=""
    for s in $srcs; do
        if (cd "$tmp" && gcc -MM "$s.c" | tr -d '\\\n' | tr ' ' '\n' | grep -qx "$touched"); then want_set="$want_set $s.o"; fi
    done
    want_set="calc$want_set"
    want_sorted=$(printf '%s\n' $want_set | sort | tr '\n' ' ')
    r=$(rebuilt)
    if [ "$r" != "$want_sorted" ]; then
        fail "After touching $touched, make rebuilt: ${r:-nothing}. It should have rebuilt: $want_sorted"
    fi
done

# 4. clean, with a file called clean in the way; and .PHONY.
inlearner make >/dev/null 2>&1
inlearner touch clean
inlearner make clean >/dev/null 2>&1
if [ -e "$tmp/calc" ] || ls "$tmp"/*.o >/dev/null 2>&1; then
    fail "make clean doesn't remove calc and the object files (try it with a file named clean in the folder, too: declare the target with .PHONY)."
fi
grep -Eqs '^\.PHONY[[:space:]]*:.*\bclean\b' "$dir/Makefile" "$dir/makefile" || fail "Declare clean as a phony target with .PHONY."

# 5. CC and CFLAGS are variables the user can override.
wrap=$tmp/bd-cc
printf '#!/bin/sh\necho "$*" >> %s/cc.log\nexec gcc "$@"\n' "$tmp" > "$wrap"
chmod 755 "$wrap"; chown learner:learner "$wrap"
inlearner make CC="$wrap" CFLAGS="-DBD_PROBE -Wall" >/dev/null 2>&1
[ -f "$tmp/cc.log" ] || fail "make CC=... changed nothing: the Makefile doesn't use \$(CC) to run the compiler."
n=$(grep -c -- '-DBD_PROBE' "$tmp/cc.log")
[ "$n" -ge 4 ] || fail "make CFLAGS=... didn't reach every compile: the Makefile should pass \$(CFLAGS) when it builds the object files."
pass "Dependencies are exact: touching a header rebuilt only the objects that include it, and CC and CFLAGS can be overridden."
