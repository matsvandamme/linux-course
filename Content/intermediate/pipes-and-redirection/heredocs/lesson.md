# Here-docs and process substitution

So far, standard input has come from a file (`<`) or from another program (`|`). Sometimes the text you want to feed in is right there in your script, a few lines of configuration or a message, and creating a separate file for it would be silly. And sometimes a command insists on **file names** while what you have is a command's output. This lesson covers the shell features for both: here-documents and here-strings, and process substitution.

## Here-documents: <<EOF

A **here-document** feeds the lines that follow a command to its standard input, up to a line containing only the delimiter word you chose:

```bash
cat > greeting.txt <<EOF
Hello from a here-document.
It can span as many lines as you like.
EOF
```

Here `cat` reads the two lines from standard input and `> greeting.txt` saves them, which makes `cat > file <<EOF` the standard way to write a small file from a script. `EOF` is only a convention; any word works, as long as the closing line contains exactly that word and nothing else, not even trailing spaces.

When you type a here-document at the prompt, bash shows a `>` continuation prompt for each line until you type the delimiter.

### Unquoted delimiter: the shell expands the text

With an unquoted delimiter, the body is treated much like a double-quoted string: variables, `$( )` substitutions and `$(( ))` arithmetic are all expanded, and a backslash protects `$`, `` ` `` and `\`. Your lesson folder contains a demo script:

```console verify=output
$ cd ~/lessons/heredocs
$ cat demo/expand.sh
#!/bin/bash
name="world"
cat <<EOF
Hello, $name.
You are $(whoami), and 6 * 7 = $((6 * 7)).
A literal dollar sign: \$name
EOF
$ ./demo/expand.sh
Hello, world.
You are learner, and 6 * 7 = 42.
A literal dollar sign: $name
```

Notice that the `*` stayed a `*`: here-documents don't do filename expansion or word splitting.

### Quoted delimiter: the text is copied literally

Quote **any part** of the delimiter word, `<<'EOF'`, `<<"EOF"` or `<<\EOF`, and the shell expands nothing at all. The same body, with only the delimiter quoted:

```console verify=output
$ cd ~/lessons/heredocs
$ cat demo/literal.sh
#!/bin/bash
name="world"
cat <<'EOF'
Hello, $name.
You are $(whoami), and 6 * 7 = $((6 * 7)).
A literal dollar sign: \$name
EOF
$ ./demo/literal.sh
Hello, $name.
You are $(whoami), and 6 * 7 = $((6 * 7)).
A literal dollar sign: \$name
```

Even the backslash came through unchanged. So the rule is:

- **unquoted** (`<<EOF`) when you want the shell to fill in values, as in a config file built from variables;
- **quoted** (`<<'EOF'`) when the text contains `$` that must stay as written, such as a script you're generating, or text you'd simply like to keep exactly as typed.

> [!WARNING]
> The common mistake is writing a script with an unquoted here-doc. Every `$1` and `$(...)` inside is replaced while the file is being *written*, usually by an empty string, and the script you end up with is broken. If the text contains a `$`, decide deliberately which kind you need.

::exercise[config-with-vars]

::exercise[literal-script]

### Indented here-docs: <<-

Inside an `if` or a function, you'll want to indent the here-document with the rest of the code. With `<<-`, the shell removes **leading tab characters** from every line of the body and from the delimiter line. `cat -T` shows tabs as `^I`:

```console verify=output
$ cd ~/lessons/heredocs
$ cat -T demo/indent.sh
#!/bin/bash
if true; then
^Icat <<-EOF
^I^IIndented with tabs in the script,
^I^Ibut not in the output.
^IEOF
fi
$ ./demo/indent.sh
Indented with tabs in the script,
but not in the output.
```

Only tabs are stripped, never spaces. If your editor turns the Tab key into spaces, the closing `EOF` line isn't recognised and bash complains that the here-document is delimited by end-of-file. Because pressing Tab at the prompt triggers completion, `<<-` is really a feature for script files.

## Here-strings: <<<

A **here-string** is the one-line version: `command <<< "text"` feeds the text, plus a newline, to standard input. It saves an `echo ... |` and doesn't start an extra process:

```console verify=output
$ wc -c <<< "hello"
6
$ tr a-z A-Z <<< "shout this"
SHOUT THIS
$ read -r first rest <<< "one two three"; echo "first=$first rest=$rest"
first=one rest=two three
```

`wc` counted 6 bytes: five letters and the newline bash added. The word after `<<<` is expanded like a normal argument (variables, `$( )`), but isn't split into words or matched against file names.

## Process substitution: <( ) and >( )

Some commands need two inputs at once, and can only get them as file names. `comm` compares two **sorted** files line by line. Your lesson folder has two unsorted lists of who was in the office on Monday and Tuesday. You could sort each into a temporary file first, but process substitution makes the temporary files unnecessary:

```console verify=output
$ cd ~/lessons/heredocs
$ comm -12 <(sort monday.txt) <(sort tuesday.txt)
alice
bob
$ comm -23 <(sort monday.txt) <(sort tuesday.txt)
carol
dave
```

`comm` prints three columns: lines only in the first file, lines only in the second, and lines in both. `-1`, `-2` and `-3` hide columns, so `-12` shows only the lines in both, and `-23` only the lines unique to the first file. `diff` works the same way:

```console verify=output exit=1
$ cd ~/lessons/heredocs
$ diff <(sort monday.txt) <(sort tuesday.txt)
3,4c3
< carol
< dave
---
> erin
```

(`diff` exits with status 1 when the inputs differ.)

### What <( ) really is

`<(list)` runs `list` in the background with its standard output connected to a pipe, and replaces itself with a **file name** that leads to the read end of that pipe. On Linux that name is under `/dev/fd`:

```console verify=output
$ echo <(true) | cut -d/ -f1-3
/dev/fd
```

The full name is something like `/dev/fd/63`. `/dev/fd` is a link to `/proc/self/fd`, the directory of the current process's own file descriptors you met in the first lesson, so `/dev/fd/63` simply means "my descriptor 63", which bash left open on the pipe. The command opens it like any file and reads the output of `list`. Since it's a pipe, it can only be read once, from start to end; a program that wants to jump around in a file won't work with it.

> [!NOTE]
> There must be no space between `<` and `(`. `< (sort monday.txt)` is a syntax error, because `<` followed by a space is an ordinary input redirection.

### Keeping variables: done < <(...)

Process substitution also fixes the pipeline surprise from the previous lesson. Each stage of a pipeline runs in its own subshell, so a loop at the end of a pipe can't change your variables:

```console verify=output
$ count=0; printf '%s\n' a b c | while read -r line; do count=$((count + 1)); done; echo "count=$count"
count=0
$ count=0; while read -r line; do count=$((count + 1)); done < <(printf '%s\n' a b c); echo "count=$count"
count=3
```

In the second form the loop runs in the current shell and reads from a redirected file name, so `count` survives. The first `<` is an ordinary input redirection; the `<(...)` after the space is the process substitution.

### Writing to a process: >( )

`>(list)` is the mirror image: it gives a file name that, when written to, feeds `list`'s standard input. It's handy with commands that write to files, like `tee`, which you can make split one stream into several processing chains:

```bash
cd ~/lessons/heredocs
tee >(sort > sorted.txt) >(wc -l > count.txt) < monday.txt > /dev/null
```

`tee` thinks it's writing two files; really it's feeding one `sort` and one `wc`. The processes inside `>( )` run in the background, and bash doesn't wait for them, so `sorted.txt` may not be complete at the exact moment the prompt comes back. For anything that must be finished before the next step, prefer a plain pipeline or a temporary file.

::exercise[missing-packages]

## What you learned

- `cmd <<EOF` feeds the following lines to stdin; with an unquoted delimiter they are expanded like a double-quoted string, with a quoted one (`<<'EOF'`) they are copied literally.
- `<<-` strips leading tabs, not spaces, so here-docs can be indented in scripts.
- `cmd <<< "text"` feeds a single expanded string, plus a newline, to stdin.
- `<(list)` and `>(list)` turn a command's output or input into a file name under `/dev/fd`, which is ideal for `diff` and `comm` and for loops that must keep their variables.
