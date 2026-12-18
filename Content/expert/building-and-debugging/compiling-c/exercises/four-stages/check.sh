set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
dir=$LEARNER_HOME/lessons/compiling-c/app
record=/var/lib/linuxcourse/bd-compiling-c-limit

[ -f "$record" ] || fail "This exercise's starting state is missing. Use Reset Lesson to set it up again."
limit=$(cat "$record")
cd "$dir" 2>/dev/null || fail "The folder ~/lessons/compiling-c/app is missing. Use Reset Lesson."

for f in app.i app.s app.o app; do
    [ -f "$f" ] || fail "There's no $f in ~/lessons/compiling-c/app yet. The four files are app.i, app.s, app.o and app."
done

# Stage 1: preprocessed source. Macros expanded, includes pasted in.
grep -q '^[[:space:]]*#[[:space:]]*include' app.i && fail "app.i still contains an #include line, so it isn't preprocessor output. Which gcc option stops after the preprocessor?"
grep -q 'LIMIT' app.i && fail "app.i still contains the macro name LIMIT. The preprocessor should have replaced it with its value."
grep -q "$limit \* $limit" app.i || fail "app.i doesn't contain the expanded macro ($limit * $limit). Did you create it with the preprocessor?"
grep -q 'printf' app.i || fail "app.i has no declaration of printf, so stdio.h wasn't pasted in."

# Stage 2: assembly text.
grep -Eq '^[[:space:]]*\.file[[:space:]]+"app\.c"' app.s || fail "app.s isn't assembly generated from app.c. Which gcc option stops after the compiler proper?"
grep -q 'main' app.s || fail "app.s doesn't mention main."

# Stage 3: object file.
file -b app.o | grep -q 'relocatable' || fail "app.o isn't a relocatable object file. Use the option that compiles and assembles but doesn't link."
nm app.o | grep -Eq ' T main$' || fail "app.o doesn't define main."
nm app.o | grep -Eq ' U printf$' || fail "app.o should need printf from the C library, but doesn't list it as undefined."

# Stage 4: the linked program.
file -b app | grep -Eq 'executable' || fail "app isn't an executable. Link app.o into a program."
out=$(runuser -u learner -- "$dir/app" 2>&1)
want="limit $limit squared is $(( limit * limit ))"
[ "$out" = "$want" ] || fail "app runs but prints the wrong thing. Expected \"$want\"."
pass "All four stages are there: preprocessed text, assembly, an object with printf still undefined, and the linked program."
