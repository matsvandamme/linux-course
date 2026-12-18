# Variables, quoting and expansion

Before bash runs a command, it rewrites the line you typed: it replaces variables with their values, runs command substitutions, does arithmetic, splits words and matches file names. This is called **expansion**, and nearly every scripting bug a beginner meets, from a file name with a space to a lost argument, is an expansion bug. In this lesson you'll learn what bash does, in which order, and how quoting controls it.

## Variables and quoting

Set a variable with `name=value`, **without spaces** around the `=`, and read it with `$name`. The kind of quotes around the text decides what bash does with it:

```console verify=output
$ name="Ada Lovelace"
$ echo 'Single quotes: $name'
Single quotes: $name
$ echo "Double quotes: $name"
Double quotes: Ada Lovelace
$ echo "Escaped: \$name, and a quote: \""
Escaped: $name, and a quote: "
$ echo "${name}'s notes"
Ada Lovelace's notes
```

- **Single quotes** keep every character literally. Nothing inside them is expanded.
- **Double quotes** still expand `$` (variables, `$(…)` and `$((…))`) and backquotes, and a backslash still escapes `$`, `"`, `\`, the backquote and a newline. Everything else is literal, including spaces and `*`.
- **Braces** mark where a name ends: `${name}'s` is clear, while `$names` would look up a variable called `names`.

With spaces around `=`, bash sees a command called `greeting` with two arguments:

```console verify=output
$ greeting = hello; echo "exit status: $?"
bash: greeting: command not found
exit status: 127
```

## The order of expansions

bash expands a command line in a fixed order, and each step works on the result of the one before:

| Step | Example | Becomes |
|---|---|---|
| 1. Brace expansion | `file{1,2}.txt` | `file1.txt file2.txt` |
| 2. Tilde expansion | `~/notes` | `/home/learner/notes` |
| 2. Parameter expansion | `$name`, `${name%.txt}` | the value |
| 2. Command substitution | `$(whoami)` | `learner` |
| 2. Arithmetic expansion | `$(( 6 * 7 ))` | `42` |
| 3. Word splitting | unquoted results | separate words |
| 4. Filename expansion (globbing) | `*.txt` | matching file names |
| 5. Quote removal | `"a b"` | `a b` |

The four step-2 expansions happen together, from left to right along the line. Two consequences surprise people:

```console verify=output
$ n=3
$ echo {1..$n}
{1..3}
$ echo {1..3} ~ "~"
1 2 3 /home/learner ~
$ q='"two words"'
$ printf '[%s]\n' $q
["two]
[words"]
```

- Brace expansion runs *before* variables are expanded, so `{1..$n}` never sees the `3`. (A loop does this job; see the Loops lesson.)
- Quoting stops tilde expansion: `"~"` stays a tilde.
- Quote removal only removes the quotes **you typed**. Quotes that come out of a variable are ordinary characters, so you can't store "quoting" in a variable. (`printf '[%s]\n'` prints each argument it receives in brackets, which makes word boundaries visible.)

## Why "$var" needs quotes

Steps 3 and 4 only touch **unquoted** results. An unquoted `$file` is split at spaces, tabs and newlines (the characters in the `IFS` variable), and every piece that contains `*`, `?` or `[` is then matched against file names. Your lesson folder has a `demo` folder to show this:

```console verify=output
$ cd ~/lessons/expansion/demo
$ printf '%s\n' *
a.txt
b.txt
deploy.sh
my notes.txt
$ file="my notes.txt"
$ printf '[%s]\n' $file
[my]
[notes.txt]
$ printf '[%s]\n' "$file"
[my notes.txt]
$ pattern="*.txt"
$ printf '[%s]\n' $pattern
[a.txt]
[b.txt]
[my notes.txt]
$ printf '[%s]\n' "$pattern"
[*.txt]
$ msg="lots    of    space"
$ echo $msg
lots of space
```

Unquoted, one file name became two arguments, a pattern turned into three file names, and repeated spaces collapsed. The rule that follows is simple: **put double quotes around every expansion**, `"$var"`, `"$(cmd)"`, `"${arr[@]}"`, unless you really want splitting and globbing. In `rm $file`, the missing quotes would delete `my` and `notes.txt` instead of `my notes.txt`.

> [!TIP]
> To print data you don't control, prefer `printf '%s\n' "$var"` to `echo "$var"`. If the value happens to be `-n` or `-e`, `echo` takes it as an option and prints something else.

## Script arguments

A script receives its arguments as **positional parameters**: `$1`, `$2` and so on (`${10}` needs braces), with their count in `$#`. `"$@"` expands to all of them, each one a separate word, exactly as given. `set --` sets them in your shell, so you can try this at the prompt:

```console verify=output
$ set -- one "two words" '*'
$ echo "$#"
3
$ echo "$1|$2|$3"
one|two words|*
$ printf '[%s]\n' "$@"
[one]
[two words]
[*]
```

## Parameter expansion: trimming and replacing

Inside `${…}`, bash can do much more than read a value. These forms trim a pattern (the same `*` and `?` wildcards as file names) from the start or the end, and replace text:

| Form | Result |
|---|---|
| `${#var}` | the length of the value |
| `${var#pattern}`, `${var##pattern}` | remove the shortest / longest match from the **start** |
| `${var%pattern}`, `${var%%pattern}` | remove the shortest / longest match from the **end** |
| `${var/old/new}`, `${var//old/new}` | replace the first / every match |
| `${var,,}`, `${var^^}` | the value in lower / upper case |

```console verify=output
$ path=/home/learner/photos/holiday.beach.jpg
$ echo "${#path}"
38
$ echo "${path##*/}"
holiday.beach.jpg
$ echo "${path%/*}"
/home/learner/photos
$ echo "${path%.*}"
/home/learner/photos/holiday.beach
$ echo "${path%%.*}"
/home/learner/photos/holiday
$ echo "${path#*.}"
beach.jpg
$ echo "${path//o/0}"
/h0me/learner/ph0t0s/h0liday.beach.jpg
```

A way to remember them: on a keyboard, `#` is to the left of `$` and `%` to the right, so `#` trims the left end and `%` the right end. Doubling the symbol makes the match as long as possible. These forms run inside bash, so they're much faster than starting `basename` or `sed` for every file.

::exercise[file-parts]

## Defaults, command substitution and arithmetic

Four forms deal with variables that are **unset or empty**:

| Form | If `var` is unset or empty |
|---|---|
| `${var:-word}` | use `word` instead (`var` stays unchanged) |
| `${var:=word}` | assign `word` to `var`, then use it |
| `${var:?message}` | print `message` on standard error and abort |
| `${var:+word}` | use nothing; otherwise use `word` |

Without the colon, as in `${var-word}`, only an *unset* variable counts; an empty one is used as it is.

```console verify=output
$ unset colour
$ echo "${colour:-blue}"
blue
$ echo "colour is now [$colour]"
colour is now []
$ echo "${colour:=green}"
green
$ echo "colour is now [$colour]"
colour is now [green]
$ empty=""
$ echo "[${empty:-fallback}] [${empty-fallback}]"
[fallback] []
```

`${1:?message}` is the shortest way to make a script refuse to run without its argument. In a script, the error ends the whole script with a non-zero exit status:

```console verify=output
$ cd ~/lessons/expansion/demo
$ cat deploy.sh
#!/bin/bash
target=${1:?usage: deploy.sh TARGET}
echo "Deploying to $target"
$ ./deploy.sh staging
Deploying to staging
$ ./deploy.sh; echo "exit status: $?"
./deploy.sh: line 2: 1: usage: deploy.sh TARGET
exit status: 1
```

**Command substitution**, `$(command)`, runs a command and puts its output in place, with trailing newlines removed. **Arithmetic expansion**, `$(( expression ))`, computes with whole numbers. Inside it, variables don't need a `$`:

```console verify=output exit=1
$ count=$(printf '%s\n' ~/lessons/expansion/demo/* | wc -l)
$ echo "The demo folder holds $count files"
The demo folder holds 4 files
$ echo $(( 7 / 2 )) $(( 7 % 2 )) $(( 2 ** 10 ))
3 1 1024
$ width=4 height=3
$ echo "area: $(( width * height ))"
area: 12
$ (( width += 1 )); echo "$width"
5
$ echo $(( 010 + 1 ))
9
$ echo $(( 08 + 1 ))
bash: 08: value too great for base (error token is "08")
```

Division truncates (7 / 2 is 3), and `%` is the remainder. `(( … ))` on its own evaluates an expression without printing anything, handy for counters. Watch out for leading zeros: like C, bash reads `010` as **octal**, so it's 8, and `08` is an error. `$(( 10#08 ))` forces base 10, which matters when you compute with values such as `date +%m`.

::exercise[rectangle]

## Arrays

An **indexed array** holds a list of values, numbered from 0. Quoting works just as with `"$@"`:

```console verify=output
$ fruits=(apple "passion fruit" cherry)
$ echo "${#fruits[@]}"
3
$ echo "${fruits[1]}"
passion fruit
$ printf '[%s]\n' "${fruits[@]}"
[apple]
[passion fruit]
[cherry]
$ printf '[%s]\n' "${fruits[*]}"
[apple passion fruit cherry]
$ fruits+=(damson)
$ echo "${fruits[-1]} and ${fruits[@]:1:2}"
damson and passion fruit cherry
$ echo "${!fruits[@]}"
0 1 2 3
```

- `"${arr[@]}"` gives every element as a separate word. This is the form you want almost always.
- `"${arr[*]}"` joins all elements into one word, and an unquoted `${arr[@]}` is split and globbed like any unquoted expansion.
- `${#arr[@]}` is the number of elements, `${arr[-1]}` the last one, `${arr[@]:1:2}` two elements starting at index 1, and `${!arr[@]}` the indexes.
- `arr+=(…)` appends. `args=("$@")` copies a script's arguments into an array.

An **associative array** uses strings as keys. You must create it with `declare -A` first:

```console verify=output
$ declare -A capital=([France]=Paris [Japan]=Tokyo)
$ capital[Peru]=Lima
$ echo "${capital[Japan]}"
Tokyo
$ echo "${#capital[@]}"
3
$ echo "${capital[Spain]:-unknown}"
unknown
$ printf '%s\n' "${!capital[@]}" | sort
France
Japan
Peru
```

The keys come back in no particular order, which is why the last command sorts them.

::exercise[array-args]

## What you learned

- Single quotes keep everything literal; double quotes still expand `$`. Assignments have no spaces around `=`.
- bash expands in order: brace, then tilde, parameter, command and arithmetic together, then word splitting, globbing and quote removal. Quote every expansion, `"$var"`, to switch off splitting and globbing.
- `${var#…}`, `${var%…}`, `${var//…/…}` and `${#var}` trim, replace and measure; `${var:-…}`, `${var:=…}` and `${var:?…}` handle missing values.
- `$(…)` captures output, and `$((…))` does whole-number arithmetic (beware leading zeros).
- `"${arr[@]}"` expands an array element by element; `declare -A` makes an associative array.
