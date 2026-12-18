# Programming with awk

`grep` finds lines and `sed` edits them, but as soon as you want to *calculate* something, a total per user, an average, the largest value, you need `awk`. It's a small programming language built around one idea: read the input record by record, split each record into fields, and run your code on the ones that match a pattern. A surprising amount of everyday data work fits in one line of `awk`. The practice files are in `~/lessons/awk`.

## Records and fields

`awk` reads its input one **record** at a time, by default one line. It splits each record into **fields**, by default at runs of spaces and tabs, ignoring leading and trailing blanks. Inside the program:

| Name | Meaning |
|---|---|
| `$0` | the whole record |
| `$1`, `$2`, … | the first, second, … field |
| `NF` | the number of fields in this record, so `$NF` is the last field |
| `NR` | the number of records read so far: the current line number |
| `FS` | the input field separator (set it with `-F`) |
| `OFS` | the output field separator, a space by default |

```console verify=output
$ cd ~/lessons/awk
$ cat scores.txt
alice math 82
bob math 67
alice physics 91
carol math 74
bob physics 88
$ awk '{ print $1, $3 }' scores.txt
alice 82
bob 67
alice 91
carol 74
bob 88
$ awk '{ print NR ": " $NF " (" NF " fields)" }' scores.txt
1: 82 (3 fields)
2: 67 (3 fields)
3: 91 (3 fields)
4: 74 (3 fields)
5: 88 (3 fields)
```

In `print`, a comma between items inserts `OFS`; items written next to each other are simply joined, which is how `NR ": " $NF` builds one string. Always put the program in single quotes, so the shell leaves `$1` alone for `awk`.

For other separators, give `-F`. Here `/etc/passwd`, whose fields are separated by colons:

```console verify=output
$ awk -F: '$3 >= 1000 { print $1, $3 }' /etc/passwd
nobody 65534
learner 1000
```

## Patterns and actions

An `awk` program is a list of `pattern { action }` rules. For each record, `awk` tries every rule in order and runs the action when the pattern is true:

- leave out the pattern, and the action runs for every record;
- leave out the action, and `awk` prints the matching record, as if you'd written `{ print }`.

```console verify=output
$ cd ~/lessons/awk
$ awk '/physics/' scores.txt
alice physics 91
bob physics 88
$ awk '$3 > 80' scores.txt
alice math 82
alice physics 91
bob physics 88
$ awk '$1 == "bob" && $3 > 80 { print $2 }' scores.txt
physics
$ awk '$2 ~ /^ma/ { print $1 }' scores.txt
alice
bob
carol
```

Patterns can be regular expressions (EREs, as in `grep -E`) that match the whole record, comparisons, `~` and `!~` to match a regex against one field, and any combination with `&&`, `||` and `!`.

### Numbers or strings?

A field that looks like a number is compared as a number, so `$3 > 80` works as you'd expect. Constants in quotes are strings, though, and strings compare character by character:

```console verify=output
$ awk 'BEGIN { print ("10" < "9"), (10 < 9) }'
1 0
```

As strings, `"10"` sorts before `"9"`, because `1` comes before `9`. If a comparison gives odd results, check whether one side is a quoted string.

::exercise[large-transfers]

## BEGIN, END and variables

Two special patterns run outside the record loop: `BEGIN` before the first record is read, and `END` after the last. Variables need no declaration: an unset variable is `0` in arithmetic and the empty string in text. Together they make totals and averages one-liners:

```console verify=output
$ cd ~/lessons/awk
$ awk '{ sum += $3 } END { print sum, sum / NR }' scores.txt
402 80.4
$ awk 'BEGIN { print "Scores report" } { n++ } END { print n " lines" }' scores.txt
Scores report
5 lines
```

In `END`, `NR` still holds the number of the last record, so it's the line count.

### printf

`print` is quick, but for aligned output use `printf`, which works like the shell's and C's `printf`: a format string with one conversion per value, and no automatic newline.

| Conversion | Prints |
|---|---|
| `%s` | a string |
| `%d` | an integer |
| `%.1f` | a number with one decimal |
| `%-10s` | a string left-aligned in 10 columns |
| `%8d` | an integer right-aligned in 8 columns |

```console verify=output
$ cd ~/lessons/awk
$ awk '{ printf "%-6s %-8s %3d\n", $1, $2, $3 }' scores.txt
alice  math      82
bob    math      67
alice  physics   91
carol  math      74
bob    physics   88
```

### Changing fields and OFS

Assigning to a field makes `awk` rebuild `$0` with `OFS` between the fields. The idiom `$1 = $1` forces that rebuild without changing anything, which is a neat way to convert separators:

```console verify=output
$ echo 'a b   c' | awk -v OFS=, '{ print }'
a b   c
$ echo 'a b   c' | awk -v OFS=, '{ $1 = $1; print }'
a,b,c
```

`-v name=value` sets a variable before the program starts; it's also how you pass shell values into `awk` safely, as in `awk -v limit="$max" '$3 > limit'`.

## Associative arrays

`awk`'s arrays are **associative**: the index is any string, such as a user name. That's exactly what you need to group and count:

```console verify=output
$ cd ~/lessons/awk
$ awk '{ total[$1] += $3; count[$1]++ } END { for (s in total) printf "%-6s %4d %5.1f\n", s, total[s], total[s] / count[s] }' scores.txt | sort
alice   173  86.5
bob     155  77.5
carol    74  74.0
```

- `total[$1] += $3` adds this line's score to the entry for this student, creating it at 0 the first time.
- `for (s in total)` loops over the indexes, but in **no defined order**: it depends on the implementation and on the data. When order matters, pipe the output through `sort`.
- `if (key in array)` tests for an entry without creating it, and `delete array[key]` removes one.

::exercise[user-report]

## mawk and gawk

There are several implementations of `awk`, and Ubuntu has two. `mawk`, a small and fast implementation, is installed on every Ubuntu system (its package priority is *required*), and it's what `awk` runs on a stock install. GNU `awk`, `gawk`, is optional. When you install it, as this course's image does, the `awk` command switches to `gawk`, because Debian's *alternatives* system prefers it (priority 10 against `mawk`'s 5):

```console verify=output
$ readlink -f /usr/bin/awk
/usr/bin/gawk
```

Everything above works in both. The differences show up with non-ASCII text and with `gawk`'s extensions:

```console verify=output exit=2
$ printf 'café\n' | mawk '{ print length($0), toupper($0) }'
5 CAFé
$ printf 'café\n' | gawk '{ print length($0), toupper($0) }'
4 CAFÉ
$ gawk 'BEGIN { print gensub(/(o+)/, "[\\1]", "g", "foo boo") }'
f[oo] b[oo]
$ mawk 'BEGIN { print gensub(/(o+)/, "[\\1]", "g", "foo boo") }'
mawk: line 2: function gensub never defined
```

- `mawk` works in bytes: `é` is two bytes in UTF-8, so the length is 5 and `toupper` leaves it alone. `gawk` is multibyte aware, so `length`, `substr`, `index` and `match` count characters.
- `gawk` adds functions such as `gensub` (substitution with back-references) and `asort` (sort an array), and `PROCINFO["sorted_in"]` to control the `for (k in a)` order. `mawk` doesn't have them: calling an unknown function stops it with an error.
- `gawk` also understands `\<`, `\>` and `\y` as word boundaries in regexes; `mawk` doesn't, and silently fails to match. In scripts that must run on both, stick to POSIX regex features.

> [!TIP]
> If a script relies on a `gawk` feature, call `gawk` explicitly instead of `awk`, so it fails clearly on a system where `awk` is `mawk`.

## What you learned

- `awk` splits each record into fields `$1`…`$NF`; `-F` sets the input separator and `OFS` the output one.
- A program is `pattern { action }` rules; `BEGIN` and `END` run before and after the input.
- Variables start as 0 or empty, associative arrays group by any key, and `for (k in a)` has no defined order, so sort the output.
- `printf` gives aligned, formatted output.
- Ubuntu's default `awk` is `mawk`; installing `gawk` makes `awk` run `gawk`, which counts characters rather than bytes and adds extensions such as `gensub`.
