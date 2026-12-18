# Regular expressions

In the Beginner `grep` lesson you searched for words and simple patterns. Behind those patterns is a small language, the **regular expression** (regex), and `grep`, `sed`, `awk`, `less`, `vim` and many more all speak it. In this lesson you'll learn it precisely, so you can write a pattern that matches exactly what you mean, and nothing else.

POSIX defines two flavours. **Basic regular expressions (BRE)** are what `grep` and `sed` use by default, and they're the subject of this lesson. **Extended regular expressions (ERE)** follow in the next one. The practice files are in `~/lessons/regex-basics`.

## Ordinary and special characters

A regex is a string of characters. Most of them are **ordinary** and match themselves: the pattern `cat` matches the three letters c, a, t in a row, anywhere in a line. In a BRE only a handful of characters are **special**:

| Character | Meaning in a BRE |
|---|---|
| `.` | any single character |
| `*` | zero or more of the item before it |
| `^` | start of the line (at the start of the pattern) |
| `$` | end of the line (at the end of the pattern) |
| `[ ]` | a bracket expression: one character from a set |
| `\` | escape: turns a special character into an ordinary one, and some ordinary ones into operators |

Always put the pattern in **single quotes**. Many of these characters mean something to the shell too, and single quotes hand them to `grep` untouched.

```console verify=output
$ cd ~/lessons/regex-basics
$ cat spellings.txt
colour
color
colr
coloour
col.r
$ grep 'col.r' spellings.txt
color
col.r
$ grep 'col\.r' spellings.txt
col.r
```

`col.r` matched `color` because `.` stands for any one character, here the `o`. To match a real dot, escape it: `\.`. Forgetting that is the most common regex bug, and it's sneaky, because the pattern usually still matches the lines you wanted, plus a few you didn't.

## Repetition: * and intervals

`*` means "zero or more of the item just before it". The item is a single character, a bracket expression or a group (more on groups below).

```console verify=output
$ cd ~/lessons/regex-basics
$ grep 'colou*r' spellings.txt
colour
color
$ grep 'o\{2\}' spellings.txt
coloour
$ grep 'colou\?r' spellings.txt
colour
color
```

- `colou*r` accepts any number of `u`s, including none, so it matches `colour` and `color`. The `*` applies only to the `u`: `colr` lacks the required `o`, and `coloour` has an `o` where only `u`s or the `r` may follow.
- An **interval** gives exact counts: `\{2\}` is exactly two, `\{2,4\}` two to four, and `\{2,\}` two or more. In a BRE the braces need backslashes; a bare `{` is an ordinary character.
- `\?` (zero or one), `\+` (one or more) and `\|` (either-or, as in `cat\|dog`) are **GNU extensions** to BRE. They work in GNU `grep` and `sed`, but not in every `grep`. The portable way to get them is ERE, in the next lesson, where you write them without backslashes.

> [!NOTE]
> A `*` at the very start of a BRE has nothing to repeat, so it's an ordinary asterisk: `grep '*star'` finds the text `*star`. Don't rely on that; write `\*` when you mean a literal star.

## Anchors

`^` matches the empty string at the start of a line and `$` the empty string at the end. They don't match characters; they pin the pattern to a position.

```console verify=output
$ cd ~/lessons/regex-basics
$ cat stock.txt
# stock list
ID-1042 widget 12.50
id-77 gadget 3

ID-2001 sprocket 0.75
Total: $15.25
$ grep '^ID' stock.txt
ID-1042 widget 12.50
ID-2001 sprocket 0.75
$ grep '5$' stock.txt
ID-2001 sprocket 0.75
Total: $15.25
$ grep -c '^$' stock.txt
1
$ grep 'l: $1' stock.txt
Total: $15.25
```

- `^ID` matches only lines that *start* with `ID`, so `id-77` and lines with `ID` in the middle are out.
- `^$` is a line with nothing between start and end: an empty line. `grep -c` counts matching lines.
- In a BRE, `^` is an anchor only at the start of the pattern and `$` only at the end. Anywhere else they're ordinary characters, which is why `l: $1` found the dollar sign. That's convenient, but it's another rule to remember; `\$` is clearer.
- `grep -x` is shorthand for "the pattern must match the whole line", the same as wrapping it in `^` and `$`.

## Bracket expressions

A **bracket expression** matches exactly one character from a set:

| Pattern | Matches one character that is… |
|---|---|
| `[aeiou]` | a, e, i, o or u |
| `[0-9]` | in the range 0 to 9 |
| `[^0-9]` | anything *except* a digit (`^` first means "not") |
| `[]x]` | `]` or `x` (`]` must come first to be a member) |
| `[a-z-]` | a lowercase letter or a dash (`-` last is a member) |
| `[.*]` | a dot or a star: special characters lose their meaning inside brackets |

### POSIX character classes

Inside a bracket expression you can name a whole class of characters. The brackets of the class name are part of the name, so there are two pairs:

| Class | Characters |
|---|---|
| `[[:digit:]]` | digits 0–9 |
| `[[:alpha:]]` | letters |
| `[[:alnum:]]` | letters and digits |
| `[[:upper:]]`, `[[:lower:]]` | upper- or lower-case letters |
| `[[:space:]]` | whitespace: space, tab, newline, carriage return, … |
| `[[:blank:]]` | space and tab only |
| `[[:punct:]]` | punctuation |

You can mix them with other members, as in `[[:digit:].]` for a digit or a dot. Forgetting the outer brackets is a classic mistake, and GNU `grep` refuses it instead of guessing:

```console verify=output exit=2
$ cd ~/lessons/regex-basics
$ grep '[:upper:]' stock.txt
grep: character class syntax is [[:space:]], not [:space:]
```

Exit status 2 means "error", which is different from 1, "no lines matched".

### The locale caveat

What counts as a letter depends on the **locale**, the language settings in `LC_ALL`, `LC_CTYPE` and `LANG`. This container uses `C.UTF-8`, which understands Unicode letters. The classic `C` locale works byte by byte and only knows ASCII:

```console verify=output
$ cd ~/lessons/regex-basics
$ grep -o '[[:alpha:]][[:alpha:]]*' places.txt
café
Zoë
Ghent
$ LC_ALL=C grep -o '[[:alpha:]][[:alpha:]]*' places.txt
caf
Zo
Ghent
```

`-o` prints only the matching part of each line, one match per line. Under `LC_ALL=C`, `é` and `ë` are two bytes each and neither is a letter, so the matches stop early.

Ranges such as `[a-z]` are worse: outside the C locale, POSIX leaves their meaning to the locale's collation order, and in some locales `[a-z]` also matches upper-case letters. The GNU `grep` manual's advice: use a class like `[[:lower:]]`, or set `LC_ALL=C` when you need the traditional byte ranges.

::exercise[valid-codes]

## Matching is greedy

When a pattern could match in several places, the regex engine picks the match that starts **leftmost**, and of those, the **longest**. So `.*` swallows as much as it can:

```console verify=output
$ cd ~/lessons/regex-basics
$ grep -o '<.*>' tags.html
<b>bold</b> and <i>italic</i>
$ grep -o '<[^>]*>' tags.html
<b>
</b>
<i>
</i>
```

You probably wanted the four tags, but `<.*>` ran from the first `<` to the last `>`. The fix is a negated bracket expression: `<[^>]*>` means "a `<`, then any characters that are *not* `>`, then `>`", so a match can never run past the first closing bracket. "Anything but the delimiter" is the standard way to stop a greedy match.

## Groups and back-references

`\(` and `\)` group part of a pattern. A group can be repeated as one unit, `\(ab\)*` matches `ab`, `abab` and so on, and, more interestingly, it **remembers** what it matched. A **back-reference** `\1` matches the same text the first group matched, `\2` the second, up to `\9`.

That makes it possible to find doubled words, a typo spell checkers often miss:

```console verify=output
$ cd ~/lessons/regex-basics
$ cat notes.txt
Paris in the the spring
this is fine
a clean line
I said no no
$ grep '\([[:alpha:]][[:alpha:]]*\) \1' notes.txt
Paris in the the spring
this is fine
I said no no
$ grep '\<\([[:alpha:]][[:alpha:]]*\) \1\>' notes.txt
Paris in the the spring
I said no no
```

The first attempt has a false positive: in `this is fine`, the group matched `is` at the end of `this`, and `\1` matched the word `is`. The group needs to start and end on **word boundaries**. GNU `grep` has `\<` (start of a word) and `\>` (end of a word), and `\b` for either. Like `\+`, they're GNU extensions, but every Linux system you'll meet has them.

> [!TIP]
> When a regex surprises you, run it with `grep -o`. Seeing exactly *which* text matched usually explains the surprise at once.

::exercise[doubled-words]

## What you learned

- In a BRE, `.`, `*`, `^`, `$`, `[` and `\` are special; escape them with `\` to match them literally, and quote patterns with single quotes.
- Intervals are `\{n,m\}` in a BRE; `\?`, `\+` and `\|` are GNU extensions.
- Bracket expressions match one character, POSIX classes like `[[:digit:]]` name sets, and both depend on the locale.
- Matching is leftmost-longest, so `.*` is greedy; `[^x]*` stops at the next `x`.
- `\(…\)` groups and `\1` refers back to what the group matched; `\<` and `\>` anchor to word boundaries.
