# Searching text with grep

A busy server writes thousands of log lines a day, and a configuration directory can hold hundreds of files. You rarely want to read them all: you want *the lines that matter*. `grep` prints exactly those, the lines that match a pattern. It's one of the most used commands on any Linux system.

Your lesson folder, `~/lessons/grep`, holds a short application log, a small server config, a list of product codes, a week of SSH login records and a folder of recipes.

## The basic search

Give `grep` a pattern and one or more files. It prints every line that contains the pattern:

```console verify=output
$ cd ~/lessons/grep
$ grep ERROR app.log
2026-05-04 09:12:45 ERROR payment service unreachable
```

Get into the habit of putting the pattern in **single quotes**. The shell splits words at spaces before `grep` ever sees them, so without quotes, `grep` takes the first word as the pattern and the rest as file names:

```console verify=output exit=2
$ cd ~/lessons/grep
$ grep logged in app.log
grep: in: No such file or directory
app.log:2026-05-04 09:12:01 INFO  user alice logged in
app.log:2026-05-04 09:13:02 INFO  user bob logged in
app.log:2026-05-04 09:20:41 INFO  user alice logged out
```

`grep` searched for `logged` in two "files", `in` and `app.log`. Because it was given more than one file, it also put the file name in front of each match. `grep 'logged in' app.log` searches for the whole phrase.

`grep`'s **exit status** says what happened: 0 if it found at least one line, 1 if it found none, and 2 if something went wrong, like the missing file above. Scripts rely on this, as you'll see later in the course.

## The everyday options

| Option | Long form | Effect |
|---|---|---|
| `-i` | `--ignore-case` | Upper and lower case match each other |
| `-n` | `--line-number` | Put the line number in front of each match |
| `-c` | `--count` | Print only how many lines matched |
| `-v` | `--invert-match` | Print the lines that do **not** match |
| `-w` | `--word-regexp` | Match whole words only |
| `-r` | `--recursive` | Search every file in a folder and its subfolders |

Searches are case-sensitive by default, so `grep ERROR` missed a line that says `error`. `-i` finds both, and `-n` tells you where they are:

```console verify=output
$ cd ~/lessons/grep
$ grep -i error app.log
2026-05-04 09:12:45 ERROR payment service unreachable
2026-05-04 09:16:11 error retrying payment service
$ grep -n payment app.log
2:2026-05-04 09:12:45 ERROR payment service unreachable
5:2026-05-04 09:16:11 error retrying payment service
6:2026-05-04 09:17:00 INFO  payment service reachable again
```

`-c` counts matching **lines**, not matches: a line that contains the pattern twice counts once. `-v` turns the search around, which is a quick way to hide the noise:

```console verify=output
$ cd ~/lessons/grep
$ grep -c 'logged in' app.log
2
$ grep -v INFO app.log
2026-05-04 09:12:45 ERROR payment service unreachable
2026-05-04 09:15:30 WARN  disk usage at 91%
2026-05-04 09:16:11 error retrying payment service
```

Options combine: `grep -ic error app.log` counts lines containing *error* in any case.

::exercise[count-failures]

## Whole words and whole folders

`grep` looks for the pattern anywhere in the line, even in the middle of a longer word. `-w` accepts a match only when it's a word of its own: not preceded or followed by a letter, digit or underscore.

```console verify=output
$ cd ~/lessons/grep
$ grep port ports.txt
port 8080 is open
the airport shuttle leaves at nine
ports 80 and 443 are open
report port 22 to the admin
$ grep -w port ports.txt
port 8080 is open
report port 22 to the admin
```

`-r` searches a whole folder tree. Each match is prefixed with the file it came from, and `-n` adds the line number:

```console verify=output
$ cd ~/lessons/grep
$ grep -rn TODO project
project/src/main.py:2:    # TODO: read the config file
```

> [!WARNING]
> Always tell `grep -r` *where* to search. With no folder or file named, it searches the current directory, which may be far bigger than you meant. When a search spans many files, `-l` (`--files-with-matches`) prints just the names of the files that match, once each.

::exercise[whole-word]

## Patterns: basic regular expressions

The pattern you give `grep` is a **regular expression**: plain letters and digits match themselves, but some characters have special meanings. By default, `grep` uses *basic* regular expressions, and these are the pieces you'll use most:

| Pattern | Matches |
|---|---|
| `.` | any single character |
| `*` | the item before it, repeated zero or more times; `.*` means "anything at all" |
| `^` | the start of the line (when it comes first) |
| `$` | the end of the line (when it comes last) |
| `[abc]` | one character: `a`, `b` or `c` |
| `[0-9]` | one character in a range, here a digit |
| `[^abc]` | one character that is **not** `a`, `b` or `c` |
| `[[:digit:]]`, `[[:upper:]]`, `[[:lower:]]` | one digit, capital letter or small letter, whatever the language settings |
| `\.` | a backslash takes away the special meaning: a real dot |

A dot and a star together, `.*`, stand for "any text". Square brackets match one character from a set:

```console verify=output
$ cd ~/lessons/grep
$ grep 'user .* logged' app.log
2026-05-04 09:12:01 INFO  user alice logged in
2026-05-04 09:13:02 INFO  user bob logged in
2026-05-04 09:20:41 INFO  user alice logged out
$ grep '9[0-9]%' app.log
2026-05-04 09:15:30 WARN  disk usage at 91%
```

### Anchors: ^ and $

`^` and `$` don't match characters; they pin the pattern to the start or the end of the line. They're perfect for config files, where comments start with `#`:

```console verify=output
$ cd ~/lessons/grep
$ grep '^#' server.conf
# Example server settings
#Port 2222
# PasswordAuthentication yes
$ grep '^[^#]' server.conf
Port 22
PermitRootLogin no
PasswordAuthentication no
X11Forwarding no
$ grep 'no$' server.conf
PermitRootLogin no
PasswordAuthentication no
X11Forwarding no
```

Read `'^[^#]'` as "at the start of the line, one character that isn't `#`". It shows the active settings and skips the comments **and** the blank lines, because an empty line has no first character to match. (`grep -v '^#'` would have kept the blank line.) The `^` means "start of line" outside the brackets and "not" as the first thing inside them.

> [!TIP]
> Build a pattern one piece at a time and run `grep` after each step. Anchoring with `^` and `$` is often what turns "nearly right" into "exactly right": without them, a pattern for a three-letter code also matches inside a four-letter one.

In basic regular expressions, `?`, `+`, `{`, `|`, `(` and `)` are ordinary characters. They gain special meanings in *extended* regular expressions (`grep -E`), which the Intermediate text-processing module covers along with `sed` and `awk`.

::exercise[product-codes]

## What you learned

- `grep 'pattern' file` prints the matching lines; quote the pattern, and read the exit status: 0 found, 1 not found, 2 error.
- `-i` ignores case, `-n` numbers lines, `-c` counts matching lines, `-v` inverts, `-w` matches whole words and `-r` searches folders.
- In patterns, `.` is any character, `*` repeats, `[...]` is a set, and `\` makes a special character ordinary.
- `^` and `$` anchor a pattern to the start and end of the line.
