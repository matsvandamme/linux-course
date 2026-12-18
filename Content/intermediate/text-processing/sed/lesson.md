# Editing streams with sed

`sed`, the **s**tream **ed**itor, edits text without opening it in an editor. It reads input line by line, applies a small script to each line and writes the result. That makes it ideal for pipelines and scripts: changing a setting in fifty config files, cleaning up a log before you analyse it, or pulling one section out of a long document. This lesson uses GNU `sed` 4.9, the version on Ubuntu 24.04, and the practice files in `~/lessons/sed`.

## How sed works: the pattern space and the cycle

`sed` runs the same **cycle** for every input line:

1. Read the next line, remove its trailing newline and put it in the **pattern space**, `sed`'s working buffer.
2. Run the script's commands, in order, on the pattern space. A command can have an **address** that limits it to certain lines.
3. At the end of the script, print the pattern space and add the newline back, unless you used `-n`.
4. Empty the pattern space and start the next cycle.

GNU `sed` can show this happening with `--debug`:

```console verify=output
$ printf 'one\ntwo\n' | sed --debug 's/o/0/'
SED PROGRAM:
  s/o/0/
INPUT:   'STDIN' line 1
PATTERN: one
COMMAND: s/o/0/
MATCHED REGEX REGISTERS
  regex[0] = 0-1 'o'
PATTERN: 0ne
END-OF-CYCLE:
0ne
INPUT:   'STDIN' line 2
PATTERN: two
COMMAND: s/o/0/
MATCHED REGEX REGISTERS
  regex[0] = 2-3 'o'
PATTERN: tw0
END-OF-CYCLE:
tw0
```

Two consequences follow from this model. First, `sed` never sees the whole file at once, so it handles files of any size with almost no memory. Second, it doesn't change the file you read: it writes to standard output, unless you ask for an in-place edit.

## Substitution: s/regex/replacement/flags

The `s` command replaces text matched by a regular expression, a basic one by default. Without flags it replaces only the **first** match on each line:

```console verify=output
$ echo 'apple banana apple apple' | sed 's/apple/pear/'
pear banana apple apple
$ echo 'apple banana apple apple' | sed 's/apple/pear/g'
pear banana pear pear
$ echo 'apple banana apple apple' | sed 's/apple/pear/2'
apple banana pear apple
$ echo 'Apple apple' | sed 's/apple/pear/gI'
pear pear
```

| Flag | Effect |
|---|---|
| `g` | replace every match on the line, not only the first |
| `N` (a number) | replace only the Nth match |
| `I` | match case-insensitively (GNU) |
| `p` | print the pattern space if a replacement was made (useful with `-n`) |

The replacement has two special forms. `&` stands for the whole matched text, and `\1` to `\9` for what the groups matched. With `-E`, `sed` reads EREs, so groups need no backslashes:

```console verify=output
$ echo 'price: 42' | sed 's/[0-9][0-9]*/[&]/'
price: [42]
$ echo 'Smith, Anna' | sed -E 's/([^,]+), (.+)/\2 \1/'
Anna Smith
$ echo 'R&D' | sed 's/&/ and /'
R and D
$ echo '/usr/local/bin' | sed 's|/usr/local|/opt|'
/opt/bin
```

- In the *pattern*, `&` is an ordinary character. In the *replacement* it's special, so write `\&` for a literal ampersand.
- The character after `s` is the delimiter, and you can choose it. `s|/usr/local|/opt|` is much easier to read than `s/\/usr\/local/\/opt/`.

## Addresses: choosing lines

Put an **address** in front of a command to run it only on some lines. With `-n` (no automatic printing) and the `p` (print) command, an address alone turns `sed` into a line selector:

```console verify=output
$ cd ~/lessons/sed
$ cat servers.txt
# servers
web1 10.0.0.11 up
web2 10.0.0.12 down
db1 10.0.0.21 up
cache1 10.0.0.31 down
# end
$ sed -n '2p' servers.txt
web1 10.0.0.11 up
$ sed -n '$p' servers.txt
# end
$ sed -n '/down$/p' servers.txt
web2 10.0.0.12 down
cache1 10.0.0.31 down
$ sed -n '/^web2/,/^db1/p' servers.txt
web2 10.0.0.12 down
db1 10.0.0.21 up
$ sed '/^#/!s/up$/UP/' servers.txt
# servers
web1 10.0.0.11 UP
web2 10.0.0.12 down
db1 10.0.0.21 UP
cache1 10.0.0.31 down
# end
```

| Address | Selects |
|---|---|
| `3` | line 3 |
| `$` | the last line |
| `/regex/` | lines that match the regex |
| `2,4` | lines 2 to 4 |
| `/start/,/end/` | from a line matching *start* to the next line matching *end* |
| `5,+2` | line 5 and the two lines after it (GNU) |
| `1~2` | every second line, starting at line 1 (GNU) |
| `addr!` | every line the address does *not* select |

Ranges have a few rules worth knowing. The end regex is only tested from the line *after* the start, so a range always spans at least two lines, unless the input ends first. If the end never matches, the range runs to the end of the input. And once a range has ended, the next line that matches the start opens a new range:

```console verify=output
$ seq 10 | sed -n '3,/[05]/p'
3
4
5
$ seq 12 | sed -n '/[28]/,/[05]/p'
2
3
4
5
8
9
10
12
```

The first range ran from `2` to `5`. Line `8` matched the start again and opened a second range, which closed at `10`, because `10` contains a `0`. Then `12` contains a `2`, so it opened a third range; nothing closed it, so it ran to the end of the input.

To print a block that starts and ends with known marker lines, such as a certificate in a PEM file, `sed -n '/^BEGIN$/,/^END$/p'` is the classic one-liner. Anchor the markers, so a line that merely *mentions* them can't open or close the range.

::exercise[extract-cert]

## Deleting, inserting and changing lines

| Command | Effect |
|---|---|
| `d` | delete the pattern space and start the next cycle at once |
| `i text` | insert a line *before* the current line (GNU one-line form) |
| `a text` | append a line *after* the current line (GNU one-line form) |
| `c text` | replace the line with *text* |
| `q` | print the current line and quit |

```console verify=output
$ cd ~/lessons/sed
$ sed '/^#/d' servers.txt
web1 10.0.0.11 up
web2 10.0.0.12 down
db1 10.0.0.21 up
cache1 10.0.0.31 down
$ sed -e '1i # generated, do not edit' -e '/^db1/a db2 10.0.0.22 up' -e '$d' servers.txt
# generated, do not edit
# servers
web1 10.0.0.11 up
web2 10.0.0.12 down
db1 10.0.0.21 up
db2 10.0.0.22 up
cache1 10.0.0.31 down
$ sed 3q servers.txt
# servers
web1 10.0.0.11 up
web2 10.0.0.12 down
```

Each `-e` adds one command to the script, and the commands run in that order on every line. You can also separate commands with `;` in one script, `sed '/^#/d; s/up$/UP/'`, but `a`, `i` and `c` read their text up to the end of the line, so give them their own `-e`. To run several commands on the lines one address selects, group them with braces: `sed '/^web/{s/up/UP/; s/down/DOWN/}'`.

::exercise[strip-comments]

## Editing files in place

To change a file rather than print the result, use `-i` (`--in-place`). GNU `sed` writes the output to a temporary file and, at the end, renames it over the original. Give `-i` a suffix and `sed` keeps the original under that name first:

```console verify=output
$ cd ~/lessons/sed
$ cp servers.txt inplace.txt
$ sed -i.bak 's/down$/maintenance/' inplace.txt
$ cat inplace.txt
# servers
web1 10.0.0.11 up
web2 10.0.0.12 maintenance
db1 10.0.0.21 up
cache1 10.0.0.31 maintenance
# end
$ diff inplace.txt.bak servers.txt && echo 'the backup is the original'
the backup is the original
```

> [!WARNING]
> Three classic ways to lose data:
> - `sed 's/a/b/' file > file` leaves `file` **empty**. The shell truncates `file` for the redirection before `sed` even starts reading it. Use `-i`, or write to a new file.
> - `sed -n -i 's/a/b/' file` also empties the file: `-n` stops the automatic printing, and the empty output becomes the new file.
> - Running `sed -i.bak` twice overwrites the backup with the already-edited file.
>
> And mind the option order: `-i` takes an optional suffix glued to it, so `sed -Ei` is "`-E`, then `-i` without backup", but `sed -iE` means "back up with the suffix `E`".

Here's the first mistake, made safely on a copy:

```console verify=output
$ cd ~/lessons/sed
$ cp servers.txt victim.txt
$ sed 's/up/UP/' victim.txt > victim.txt
$ wc -c victim.txt
0 victim.txt
```

::exercise[fix-config]

## What you learned

- `sed` reads a line into the pattern space, runs the script, prints the result (unless `-n`) and repeats.
- `s/regex/replacement/flags` substitutes: `g` for all matches, a number for the Nth; `&` is the match and `\1` a group; `-E` switches to ERE.
- Addresses pick lines by number, `$`, regex or range, and `!` inverts them; `d`, `i`, `a`, `c` and `q` delete, insert, append, change and quit.
- `-i.bak` edits in place and keeps a backup; never redirect `sed`'s output onto its own input.
