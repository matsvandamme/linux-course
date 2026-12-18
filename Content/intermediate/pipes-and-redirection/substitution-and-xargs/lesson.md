# Command substitution and xargs

Pipes connect one program's output to another program's **input**. But many commands don't read their input at all: `mkdir`, `rm`, `cp` and `touch` want **arguments**. This lesson covers the two ways to turn output into arguments: command substitution, done by the shell, and `xargs`, a program built for the job. Along the way you'll meet the two classic traps, word splitting and file names with spaces.

## Command substitution: $( )

When the shell finds `$(command)` in a line, it runs `command` in a **subshell**, captures everything it writes to standard output, and pastes that text into the line in its place. Only then does it run the outer command:

```console verify=output
$ echo "This kernel is $(uname -s)"
This kernel is Linux
```

The captured output loses its **trailing newlines**, which is why the result fits neatly into a sentence. Newlines in the middle are kept:

```console verify=output
$ x=$(printf 'a\n\n\n'); echo "[$x]"
[a]
```

Substitutions can be nested, each with its own quotes. `command -v bash` prints where the `bash` program lives, and `dirname` keeps only its directory:

```console verify=output
$ echo "$(dirname "$(command -v bash)")"
/usr/bin
```

A typical everyday use is putting a date into a file name. `date +%F` prints the date as `YYYY-MM-DD`, which also sorts correctly:

```bash
cp notes.txt "notes-$(date +%F).txt"
```

> [!NOTE]
> You'll also see the older form with backquotes: `` `date +%F` ``. It does the same job, but backquotes can't be nested without extra backslashes and are easy to confuse with single quotes. Use `$( )` in everything you write.

::exercise[dated-backup]

## Quote your substitutions

After pasting the output in, the shell isn't finished with it. An **unquoted** substitution goes through **word splitting**, which cuts the text at spaces, tabs and newlines, and then **filename expansion**, which treats `*`, `?` and `[` as wildcards. Inside double quotes, neither happens. `printf '[%s]\n'` shows exactly which arguments a command receives, one per line:

```console verify=output
$ cd ~/lessons/substitution-and-xargs
$ cat files.txt
annual report.pdf
budget.ods
$ printf '[%s]\n' $(cat files.txt)
[annual]
[report.pdf]
[budget.ods]
$ printf '[%s]\n' "$(cat files.txt)"
[annual report.pdf
budget.ods]
```

Unquoted, `annual report.pdf` fell apart into two arguments. Quoted, the whole output arrived as one argument, newline included. Wildcards are the other surprise. In a folder holding `apple.txt` and `banana.txt`:

```console verify=output
$ cd ~/lessons/substitution-and-xargs/glob-demo
$ printf '[%s]\n' $(echo 'total: 2 * 3')
[total:]
[2]
[apple.txt]
[banana.txt]
[3]
$ printf '[%s]\n' "$(echo 'total: 2 * 3')"
[total: 2 * 3]
```

The `*` in the output was expanded to the file names in the current directory. The rule that follows is simple: **put double quotes around `$( )`** unless you really want the output split into words. And when the output is a list of file names, neither form is right: one argument per *line* is what you want, and that's a job for `xargs`.

> [!TIP]
> `$(< file)` is a faster way to write `$(cat file)`: bash reads the file itself instead of starting `cat`.

## Why xargs exists

You could pass a long list of names with `rm $(find ...)`, but there's a limit on how much a single command line can carry. When the shell starts a program, the kernel copies all its arguments and environment variables into the new process, and the `execve` system call refuses with **E2BIG**, *Argument list too long*, when they don't fit. `getconf ARG_MAX` shows the limit:

```bash
getconf ARG_MAX
```

On this system it prints `2097152`: 2 MiB, a quarter of the 8 MiB stack limit. Three hundred thousand numbers make nearly 2 MB of text, which is too much:

```console verify=output
$ /bin/echo $(seq 1 300000) > /dev/null; echo "exit: $?"
bash: /bin/echo: Argument list too long
exit: 126
```

(The example uses `/bin/echo`, the program, because bash's built-in `echo` never goes through `execve` and has no such limit.)

`xargs` solves this. It reads items from its standard input and runs a command with as many of them as fit as arguments, as many times as it takes:

```console verify=output
$ seq 1 300000 | xargs /bin/echo | wc -l
16
```

Each output line is one run of `/bin/echo`, so `xargs` split the 300,000 numbers into 16 command lines that each fit.

## Using xargs

`xargs command` appends the items it reads to `command`. With no command, it uses `echo`. By default it splits its input at blanks and newlines:

```console verify=output
$ printf '%s\n' one two three four five | xargs echo
one two three four five
$ printf '%s\n' one two three four five | xargs -n 2 echo
one two
three four
five
```

`-n 2` uses at most two items per command, so `echo` ran three times. Add `-t` and `xargs` prints each command line to standard error before running it, which is a handy way to see what it does:

```console verify=output
$ printf '%s\n' one two three | xargs -t -n 2 echo
echo one two
one two
echo three
three
```

`-I {}` runs the command **once per input line** and replaces every `{}` in it with that line. Use it when the item doesn't go at the end of the command, or must appear more than once:

```console verify=output
$ printf '%s\n' alpha beta | xargs -I {} echo "copying {} to {}.bak"
copying alpha to alpha.bak
copying beta to beta.bak
```

With `-I`, a line is one item even if it contains spaces, because only the newline separates items. `{}` is just a convention; `-I X` would make `X` the placeholder.

Finally, `-r` (`--no-run-if-empty`) skips the command entirely when there's no input. Without it, GNU `xargs` runs the command once with no items at all, which can surprise you: `find ... | xargs ls` lists the current directory when `find` finds nothing.

::exercise[conf-copies]

## File names with spaces: find -print0 and xargs -0

Default `xargs` splits at blanks, and it treats quotes and backslashes in its input as special. Both are wrong for file names, which may contain any character except `/` and the null byte. The `space-demo` folder holds one file, `old report.tmp`:

```console verify=output
$ cd ~/lessons/substitution-and-xargs
$ find space-demo -name '*.tmp' | xargs printf '[%s]\n'
[space-demo/old]
[report.tmp]
$ find space-demo -name '*.tmp' | xargs rm; echo "exit: $?"
rm: cannot remove 'space-demo/old': No such file or directory
rm: cannot remove 'report.tmp': No such file or directory
exit: 123
```

`rm` was asked to delete two files that don't exist, and the real one survived. That's the harmless outcome. If a file called `space-demo/old` *had* existed, `rm` would have deleted it. (Exit status 123 is how `xargs` reports that a command it ran failed.)

A quote in a name is worse still:

```console verify=output
$ printf '%s\n' "it's late.tmp" | xargs echo; echo "exit: $?"
xargs: unmatched single quote; by default quotes are special to xargs unless you use the -0 option
exit: 1
```

The fix is to separate names with the one byte that can never appear in them, the **null byte**. `find -print0` ends each name with a null instead of a newline, and `xargs -0` splits only at nulls and takes every other character literally:

```console verify=output
$ cd ~/lessons/substitution-and-xargs
$ find space-demo -name '*.tmp' -print0 | xargs -0 printf '[%s]\n'
[space-demo/old report.tmp]
```

One argument, exactly the file's name. Make `find -print0 | xargs -0` a habit whenever file names flow into another command.

> [!TIP]
> `find` can also run the command itself: `find space-demo -name '*.tmp' -exec rm {} +` collects the names into as few `rm` commands as fit, much like `xargs`, and has no splitting problem at all.

::exercise[clean-tmp]

## What you learned

- `$(command)` runs the command in a subshell and pastes its output, minus trailing newlines, into the command line.
- Unquoted substitutions are split into words and glob-expanded; quote them as `"$(...)"`.
- A command line has a size limit (`ARG_MAX`; E2BIG, *Argument list too long*), and `xargs` gets around it by running the command as many times as needed.
- `xargs -n` limits items per run, `-I {}` runs once per line with a placeholder, `-t` shows what runs, and `-r` skips empty input.
- `find -print0 | xargs -0` passes file names safely, whatever spaces or quotes they contain.
