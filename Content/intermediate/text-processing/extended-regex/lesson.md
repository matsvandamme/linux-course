# Extended regular expressions

All those backslashes in basic regular expressions get tiring: `\(`, `\{4\}`, `\|`. **Extended regular expressions (ERE)** are the same idea with a cleaner spelling, and they add alternation in a portable way. In this lesson you'll switch to ERE, use `grep -o` to pull data out of lines, and meet a third dialect, Perl-compatible regular expressions, with the ways it differs. The practice files are in `~/lessons/extended-regex`.

## Same language, fewer backslashes

`grep -E` (long form `--extended-regexp`) reads the pattern as an ERE. The difference to a BRE is mostly *which characters need a backslash*:

| Meaning | BRE (`grep`, `sed`) | ERE (`grep -E`, `sed -E`, `awk`) |
|---|---|---|
| zero or more | `*` | `*` |
| one or more | `\+` (GNU) | `+` |
| zero or one | `\?` (GNU) | `?` |
| interval | `\{2,4\}` | `{2,4}` |
| group | `\(…\)` | `(…)` |
| literal plus sign | `+` | `\+` |

Alternation, "either this or that", is `|` in an ERE and `\|` in a GNU BRE. The rule flips between the two: in a BRE, `+ ? { } ( )` and the bar are ordinary and become operators with a backslash; in an ERE they're operators and become ordinary with a backslash. `. * ^ $ [ \` are special in both. In GNU `grep`, BRE and ERE are "merely different notations for the same pattern-matching functionality", so pick ERE whenever a pattern has groups or repeats.

```console verify=output
$ echo 'f(x) = x+1' | grep -oE 'x\+1'
x+1
$ echo 'f(x) = x+1' | grep -oE '\(x\)'
(x)
$ echo 'f(x) = x+1' | grep -o '(x)'
(x)
```

The last line is a BRE again: there, plain `(` is an ordinary character.

> [!NOTE]
> You may see `egrep` in older scripts. On Ubuntu it's a tiny wrapper that runs `grep -E`; upstream GNU `grep` calls it obsolescent. Write `grep -E`.

## Alternation and grouping

`|` means "either the expression on the left or the one on the right". It has the **lowest precedence** of all operators: repetition binds tightest, then concatenation, then `|`. That catches people out:

```console verify=output
$ cd ~/lessons/extended-regex
$ grep -E '^cat|dog$' pets.txt
cat
dog
catalogue
hotdog
bulldog
$ grep -E '^(cat|dog)$' pets.txt
cat
dog
```

`^cat|dog$` means "`^cat`, or `dog$`": lines that start with cat or end with dog. To apply the anchors to both words, group the alternation with parentheses: `^(cat|dog)$`. Whenever you write `|`, ask yourself where the alternatives end.

## grep -o: extract, don't just filter

By default `grep` prints whole matching lines. With `-o` (`--only-matching`) it prints **each match** on its own line, which turns `grep` into a data extractor:

```console verify=output
$ echo 'ids: 17, 4 and 256' | grep -oE '[0-9]+'
17
4
256
$ echo 'ids: 17, 4 and 256' | grep -cE '[0-9]+'
1
$ echo 'ids: 17, 4 and 256' | grep -oE '[0-9]+' | wc -l
3
```

Mind the difference: `-c` counts matching **lines**, so it says 1. To count matches, count the lines that `-o` prints.

Intervals make patterns for fixed formats short. An IPv4 address is four numbers of one to three digits, separated by dots, so "a number and a dot, three times, then a number":

```console verify=output
$ echo 'from 10.0.0.15 via 192.168.1.1, version 2.4.1' | grep -oE '([0-9]{1,3}\.){3}[0-9]{1,3}'
10.0.0.15
192.168.1.1
```

The version number `2.4.1` has only three parts, so it doesn't match. The pattern isn't a full validator, though: it would also accept `999.1.1.1`. For pulling addresses out of a log that's usually good enough; checking that each part is at most 255 is a job for a program (or for `awk`, two lessons on).

::exercise[extract-ips]

## Anchoring alternatives to a field

Log levels are a classic alternation job. In a log whose lines look like `2026-12-18T11:02:41 WARN disk 85% full`, the level is the second field. Searching for just `WARN|ERROR` would also catch an INFO line whose *message* mentions an error. Pin the alternation to its place instead: `^[^ ]+ ` is "from the start, one or more non-spaces, then a space", which is exactly the timestamp field.

```bash
grep -E '^[^ ]+ (INFO|DEBUG) ' app.log
```

::exercise[problem-lines]

## Back-references in ERE

In a BRE, `\1` refers back to the first group. POSIX doesn't define back-references for EREs at all, but GNU `grep -E` supports them as an extension:

```console verify=output
$ cd ~/lessons/extended-regex
$ grep -E '^(.)(.)\2\1$' words.txt
abba
anna
noon
```

`(.)(.)\2\1` is "two characters, then the second again, then the first again": a four-letter palindrome. Use back-references sparingly: the GNU `grep` manual warns that they can greatly slow down matching, because they can generate exponentially many possibilities to explore.

## Perl-compatible regular expressions: grep -P

`grep -P` (`--perl-regexp`) uses the PCRE2 library, the dialect of Perl, Python and most programming languages. It adds things POSIX regexes don't have:

| PCRE feature | Meaning |
|---|---|
| `\d`, `\s`, `\w` | a digit, whitespace, a word character |
| `*?`, `+?` | **lazy** repetition: as *few* as possible |
| `(?<=…)` | lookbehind: preceded by …, but not part of the match |
| `\K` | forget everything matched so far: only what follows is printed by `-o` |

```console verify=output
$ cd ~/lessons/extended-regex
$ grep -oE '".*"' settings.txt
"web" role="proxy"
"café"
$ grep -oP '".*?"' settings.txt
"web"
"proxy"
"café"
$ grep -oP '(?<=user=)\w+' settings.txt
alice
$ grep -oP 'id=\K\d+' settings.txt
42
```

Lazy `.*?` stops at the first closing quote instead of the last. Lookbehind and `\K` extract a value without its label, which with POSIX regexes needs a second tool such as `sed` or `cut`.

### Where the dialects differ

The same-looking pattern can mean different things, and nothing warns you:

```console verify=output
$ echo 'dog 42' | grep -oE '\d'
d
$ echo 'dog 42' | grep -oP '\d'
4
2
$ echo 'café' | grep -oE '\w+'
café
$ echo 'café' | grep -oP '\w+'
caf
```

- `\d` is not a digit in BRE or ERE. Upstream GNU `grep` 3.8 and later warns about such a "stray backslash", but Ubuntu's build switches that warning off, so `\d` silently matches the letter `d`. In POSIX patterns, write `[0-9]` or `[[:digit:]]`.
- In `grep` 3.11, as shipped with Ubuntu 24.04, `-P` treats `\w` as ASCII only, while the GNU `\w` in BRE and ERE follows the locale and includes `é`.
- Lazy quantifiers, lookarounds and `\K` exist only with `-P`. In ERE, `.*?` is just `.*` made optional, and it's still greedy.

> [!TIP]
> Pick one dialect per pattern and stay inside it. If you need `\d`, lazy repetition or lookarounds, use `-P`; otherwise ERE is portable to `sed -E`, `awk` and other systems.

## What you learned

- ERE (`grep -E`) writes `+ ? {} () |` without backslashes; in a BRE those need a backslash, and vice versa for literals.
- `|` has the lowest precedence, so group alternatives: `^(cat|dog)$`.
- `grep -o` prints every match on its own line; `-c` counts lines, not matches.
- GNU `grep -E` supports back-references, though POSIX ERE doesn't.
- `grep -P` adds `\d`, lazy `*?`, lookarounds and `\K`, but `\d` means `d` and `\w` differs outside `-P`.
