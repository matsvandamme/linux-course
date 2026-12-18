# Loops

Scripts earn their keep when they repeat work: every file in a folder, every line of a log, every try until a server answers. bash has three loops, `for`, `while` and `until`, plus `break` and `continue` to steer them. This lesson covers all of them, and the classic mistakes in reading files line by line.

## for: once per word

`for NAME in WORDS; do …; done` runs its body once for each word, with `NAME` set to that word. The words go through the usual expansions first, so quoting decides where one word ends:

```console verify=output
$ for fruit in apple "passion fruit" cherry; do echo "I like $fruit"; done
I like apple
I like passion fruit
I like cherry
$ for i in {1..3}; do echo "round $i"; done
round 1
round 2
round 3
$ for (( i = 10; i > 0; i -= 3 )); do echo "$i"; done
10
7
4
1
```

- `"${array[@]}"` and `"$@"` are the usual word lists in scripts. `for arg; do`, with no `in`, loops over `"$@"`.
- `{1..3}` is fine for fixed ranges, but remember that brace expansion can't use variables. For a range that ends at `$n`, use the **C-style** form, `for (( start; condition; step ))`: the arithmetic happens in the loop itself.

In scripts, each part usually goes on its own line:

```text
for file in "$dir"/*.log; do
    echo "checking $file"
done
```

## Looping over files

To process files, loop over a **glob**, never over the output of `ls`. The glob hands each name to the loop as one word, whatever characters it contains:

```console verify=output
$ cd ~/lessons/loops/demo
$ for f in *.log; do echo "$f has $(wc -l < "$f") lines"; done
server1.log has 2 lines
server2.log has 1 lines
$ for f in *.csv; do echo "found: $f"; done
found: *.csv
```

Look at the second loop: there are no `.csv` files, and bash's rule for a glob that matches nothing is to leave the pattern as it is. The loop ran once, with the literal text `*.csv`. Either check each name before using it, `[[ -e $f ]] || continue`, or turn on the `nullglob` option, which makes an unmatched glob expand to nothing:

```console verify=output
$ cd ~/lessons/loops/demo
$ shopt -s nullglob
$ for f in *.csv; do echo "found: $f"; done
$ shopt -u nullglob
```

`shopt -s` sets a shell option and `shopt -u` unsets it again.

## while and until

`while COMMAND; do …; done` repeats as long as `COMMAND` succeeds, and `until` repeats as long as it fails. Like `if`, both run a command and look at its exit status:

```console verify=output
$ n=1; until (( n > 100 )); do n=$(( n * 3 )); done; echo "$n"
243
```

A common use is consuming the arguments one at a time with `shift`, which drops `$1` and moves every other argument down one place:

```console verify=output
$ set -- -v "my file" last
$ while (( $# > 0 )); do echo "next: $1"; shift; done
next: -v
next: my file
next: last
```

`shift N` drops `N` arguments at once. After `shift`, `"$@"` holds what's left, which is handy when the first argument is a setting and the rest are a command to run.

## break and continue

`continue` skips the rest of the body and starts the next round; `break` leaves the loop altogether. Both take a number to act on enclosing loops too, such as `break 2`.

```console verify=output
$ for n in 1 2 3 4 5 6 7 8; do (( n % 2 )) && continue; (( n > 6 )) && break; echo "$n"; done
2
4
6
```

Odd numbers are skipped by `continue`, and the loop stops at 8.

::exercise[retry]

## Reading a file line by line

`for line in $(cat file)` looks tempting, but it loops over **words**, not lines, and globs them too. The right tool is `read` in a `while` loop. Here's a file with traps in it: an indented line, a backslash, and a last line without a newline at the end. `cat -A` makes line ends visible as `$`:

```console verify=output
$ cd ~/lessons/loops/demo
$ cat -A lines.txt; echo
  indented$
back\slash$
no newline at the end
$ wc -l lines.txt
2 lines.txt
$ while read line; do echo "[$line]"; done < lines.txt
[indented]
[backslash]
$ while IFS= read -r line || [[ -n $line ]]; do echo "[$line]"; done < lines.txt
[  indented]
[back\slash]
[no newline at the end]
```

The naive loop got all three lines wrong. Each part of the correct version fixes one problem:

- **`IFS=`** sets `IFS` to empty for this `read` only, so it doesn't strip leading and trailing whitespace.
- **`-r`** keeps backslashes. Without it, `read` treats `\` as an escape character and removes it.
- **`|| [[ -n $line ]]`**: `read` fails when it reaches the end of the file, even if it read a final, unterminated line into `line`. This extra test lets that last line through. `wc -l` counts newline characters, so it reports only 2 lines here too.
- **`< lines.txt`** after `done` connects the file to the whole loop. Each `read` takes the next line.

`read` can also split a line into fields at the characters in `IFS`. The last variable gets the rest of the line:

```console verify=output
$ IFS=: read -r user pw uid rest <<< "learner:x:1000:1000::/home/learner:/bin/bash"
$ echo "$user has UID $uid; rest=$rest"
learner has UID 1000; rest=1000::/home/learner:/bin/bash
```

`<<<` is a *here-string*: it feeds the word that follows to the command's standard input.

::exercise[line-stats]

## The pipeline trap

Piping into a loop looks equivalent to redirecting a file, but it isn't:

```console verify=output
$ count=0
$ printf '%s\n' a b c | while read -r x; do count=$(( count + 1 )); done
$ echo "count=$count"
count=0
$ while read -r x; do count=$(( count + 1 )); done < <(printf '%s\n' a b c)
$ echo "count=$count"
count=3
```

Each part of a pipeline runs in its own **subshell**, a copy of the shell in a child process. The `while` loop counted to 3 in that copy, and the copy disappeared when the pipeline ended. Your shell's `count` never changed.

The fixes keep the loop in the current shell:

- Read a file directly: `done < "$file"`.
- Read a command's output through **process substitution**, `< <(command)`. `<(command)` runs the command and gives its output a file name, and the first `<` redirects the loop's input from it.
- In a script, `shopt -s lastpipe` makes bash run the *last* part of a pipeline in the current shell. It only works when job control is off, which is the case in scripts but not at your prompt.

> [!TIP]
> Commands inside the loop that read standard input, such as `ssh` or another `read`, will swallow the lines meant for your loop. Give them `< /dev/null`, or read the file on another file descriptor: `while IFS= read -r line <&3; do …; done 3< "$file"`.

::exercise[fix-total]

## What you learned

- `for` loops over words: a list, `"$@"`, `"${arr[@]}"` or a glob. `for (( ; ; ))` counts with arithmetic. Unmatched globs stay literal unless `nullglob` is on.
- `while` and `until` repeat on a command's exit status; `shift` walks through arguments; `break` and `continue` steer a loop.
- Read lines with `while IFS= read -r line || [[ -n $line ]]; do …; done < file`.
- A loop at the end of a pipeline runs in a subshell, so its variables are lost. Use `< file` or `< <(command)` instead.
