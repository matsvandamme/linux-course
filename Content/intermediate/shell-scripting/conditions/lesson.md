# Conditions and exit status

Scripts need to make decisions: does this file exist, did that command work, which option did the user pick? In bash, every decision is built on one small number, the **exit status** that each command leaves behind. In this lesson you'll learn to read it, test files and strings with `test` and `[[ ]]`, and branch with `if` and `case`.

## Exit status: success is zero

Every command ends with an exit status between 0 and 255, and bash keeps the last one in `$?`. **0 means success**; anything else means failure, and the number can say which kind:

```console verify=output
$ ls -d /etc; echo "exit status: $?"
/etc
exit status: 0
$ ls -d /nowhere; echo "exit status: $?"
ls: cannot access '/nowhere': No such file or directory
exit status: 2
$ grep -c nobody-here /etc/passwd; echo "exit status: $?"
0
exit status: 1
$ true; echo $?; false; echo $?
0
1
```

`ls -d` lists a directory itself rather than its contents, and `grep -c` prints the number of matching lines instead of the lines. The manual of each command documents its exit codes. `grep` returns 0 when it found a match, 1 when it didn't and 2 on an error, so its status is a yes/no answer you can act on. `true` and `false` do nothing except return 0 and 1. `$?` changes after *every* command, even `echo`, so read it straight away or save it: `status=$?`.

You've already used the simplest way to act on a status: `&&` runs the next command only if the previous one succeeded, and `||` only if it failed.

```console verify=output
$ grep -q '^learner:' /etc/passwd && echo "learner exists"
learner exists
$ mkdir /proc/nope 2>/dev/null || echo "could not create it"
could not create it
```

`grep -q` prints nothing; you only want its exit status.

## if runs a command

`if` doesn't evaluate an expression the way other languages do: it **runs a command** and looks at its exit status. Zero takes the `then` branch.

```text
if COMMAND; then
    commands run when COMMAND succeeded
elif OTHER-COMMAND; then
    commands run when OTHER-COMMAND succeeded
else
    commands run otherwise
fi
```

So `if grep -q '^learner:' /etc/passwd; then …` is perfectly normal. To compare strings, numbers and files you need a command whose job is to test things, which is where `test` comes in.

## test, [ ] and [[ ]]

`test` evaluates an expression and returns 0 (true) or 1 (false). `[` is the same command under another name, which insists on a final `]` argument. `[[ … ]]` is bash's own, smarter version, a keyword rather than a command:

```console verify=output
$ type [ test [[
[ is a shell builtin
test is a shell builtin
[[ is a shell keyword
$ test -d /etc; echo $?
0
$ [ -d /etc ]; echo $?
0
$ [ -f /etc ]; echo $?
1
```

Because `[` is an ordinary command, its arguments go through word splitting like any others, and the spaces around `[`, `]` and the operators are required. An unquoted variable breaks it:

```console verify=output
$ answer=""
$ [ $answer = yes ]; echo "exit status: $?"
bash: [: =: unary operator expected
exit status: 2
$ [ "$answer" = yes ]; echo "exit status: $?"
exit status: 1
$ answer="not sure"
$ [ $answer = yes ]; echo "exit status: $?"
bash: [: too many arguments
exit status: 2
$ [[ $answer = yes ]]; echo "exit status: $?"
exit status: 1
```

The empty variable vanished, leaving `[ = yes ]`, and the one with a space became two words. With `[`, always quote. Inside `[[ ]]`, bash doesn't split words or expand globs, so unquoted variables are safe there, and `[[` adds pattern and regex matching. In bash scripts, prefer `[[ ]]`; use `[ ]` when a script must also run under `sh`.

The most useful tests:

| Test | True when |
|---|---|
| `-e path` | something exists at `path` (symlinks are followed) |
| `-f path` / `-d path` | it's a regular file / a directory |
| `-s path` | it exists and isn't empty |
| `-r`, `-w`, `-x path` | you may read / write / execute it |
| `-L path` | it's a symbolic link |
| `-z str` / `-n str` | the string is empty / not empty |
| `a = b`, `a != b` | the strings are equal / different |
| `a -eq b`, `-ne`, `-lt`, `-le`, `-gt`, `-ge` | **numeric** comparison |

`!` negates a test, and inside `[[ ]]` you can combine tests with `&&` and `||`, for example `[[ -f $p && ! -s $p ]]` for an empty file.

## Numbers versus strings

`<` and `>` compare **strings**, in dictionary order, and `-lt` and friends compare **numbers**. Mixing them up gives answers that look right until they don't:

```console verify=output
$ [ 10 -lt 9 ]; echo $?
1
$ [[ 10 < 9 ]]; echo $?
0
$ (( 10 < 9 )); echo $?
1
$ [ 10 < 9 ]; echo "exit status: $?"
bash: 9: No such file or directory
exit status: 1
```

As strings, `"10"` sorts before `"9"`, just as "ab" sorts before "b". `(( … ))` evaluates arithmetic and returns 0 when the result is non-zero, so it's the most readable way to compare numbers. And with single brackets, `<` isn't a comparison at all: it's a **redirection** that tried to read from a file called `9`.

::exercise[classify-path]

## Patterns and regular expressions

On the right of `==` or `!=` inside `[[ ]]`, an unquoted string is a **glob pattern**, like those for file names. Quoted parts match literally:

```console verify=output
$ file="Report 2026.PDF"
$ [[ $file == *.PDF ]] && echo "ends in .PDF"
ends in .PDF
$ [[ $file == "*.PDF" ]] || echo "no literal star in the name"
no literal star in the name
$ [[ ${file,,} == *.pdf ]] && echo "a PDF, whatever the case"
a PDF, whatever the case
```

`=~` matches a POSIX **extended regular expression** instead. The match may be anywhere in the string unless you anchor it with `^` and `$`. The part that matched lands in `BASH_REMATCH[0]`, and each parenthesised group in `BASH_REMATCH[1]`, `[2]` and so on:

```console verify=output
$ re='^([0-9]{4})-([0-9]{2})-([0-9]{2})$'
$ day=2026-12-18
$ [[ $day =~ $re ]] && echo "year ${BASH_REMATCH[1]}, month ${BASH_REMATCH[2]}, day ${BASH_REMATCH[3]}"
year 2026, month 12, day 18
$ [[ 18/12/2026 =~ $re ]] || echo "no match"
no match
$ [[ axb =~ ^a.b$ ]] && echo "an unquoted dot matches any character"
an unquoted dot matches any character
$ [[ axb =~ ^a"."b$ ]] || echo "a quoted dot is literal"
a quoted dot is literal
```

Keep the regex in a variable and write `$re` **unquoted** on the right: quoting it, `"$re"`, would make the whole pattern literal text. The variable also spares you from escaping characters such as spaces and parentheses inside `[[ ]]`. To match a literal dot, write `\.` in the regex (or quote just that character, as above).

::exercise[version-regex]

## if, elif and case in scripts

Here's a complete `if` chain in a script from your lesson folder. Each `elif` is only tried when everything above it failed:

```console verify=output
$ cd ~/lessons/conditions
$ cat describe.sh
#!/bin/bash
# describe.sh NUMBER: if, elif and else in action.
n=${1:?usage: describe.sh NUMBER}
if [[ ! $n =~ ^-?[0-9]+$ ]]; then
    echo "$n is not a whole number" >&2
    exit 2
elif (( n < 0 )); then
    echo "$n is negative"
elif (( n % 2 == 0 )); then
    echo "$n is even"
else
    echo "$n is odd"
fi
$ ./describe.sh 7
7 is odd
$ ./describe.sh -3
-3 is negative
$ ./describe.sh abc; echo "exit status: $?"
abc is not a whole number
exit status: 2
```

Two habits are worth copying. Error messages go to **standard error** with `>&2`, so they don't mix with the real output. And `exit N` ends the script with a status that tells the caller what happened; by convention, 2 means "you called me wrongly".

When one value has to be compared against many patterns, `case` is clearer than a ladder of `elif`s:

```console verify=output
$ cd ~/lessons/conditions
$ cat reply.sh
#!/bin/bash
# reply.sh ANSWER: case picks the first pattern that matches.
case ${1,,} in
    y | yes) echo "agreed" ;;
    n*)      echo "refused" ;;
    *)       echo "pardon?" ;;
esac
$ ./reply.sh Yes
agreed
$ ./reply.sh NO
refused
$ ./reply.sh maybe
pardon?
```

- Each clause is one or more glob patterns separated by `|`, a `)`, commands, and `;;`.
- `case` runs the **first** clause whose pattern matches, then stops, so put specific patterns before general ones and finish with `*)` as the catch-all.
- `${1,,}` lower-cases the word first, so `Yes`, `YES` and `yes` all match `yes`.
- Rarely needed: ending a clause with `;&` falls through into the next clause's commands, and `;;&` goes on testing the following patterns.

::exercise[file-type]

## What you learned

- Every command returns an exit status; 0 is success, and `$?` holds the last one. `&&` and `||` act on it.
- `if` runs a command and branches on its status. `test`/`[ ]` and `[[ ]]` are commands for testing files, strings and numbers.
- With `[ ]`, quote every variable. `[[ ]]` doesn't split words and adds `==` glob patterns and `=~` regular expressions, with groups in `BASH_REMATCH`.
- `-lt`, `-gt` and `(( ))` compare numbers; `<` and `>` compare strings (and in `[ ]`, `<` is a redirection).
- `case` matches one word against glob patterns and runs the first matching clause.
