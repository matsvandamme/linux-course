# Counting, sorting and slicing

Logs, exports and lists are text, one record per line. A handful of small tools let you answer real questions about them in seconds: *how many lines? which visitor came most often? what's in the third column?* Each tool does one simple job, and the trick is to combine them.

Your lesson folder, `~/lessons/text-tools`, holds some small demo files plus a quiz score list, a web server access log and a user export for the exercises.

## wc: counting

`wc` (*word count*) prints three numbers for a file: lines, words and bytes, followed by the file name.

```console verify=output
$ cd ~/lessons/text-tools
$ cat poem.txt
The shell reads the line,
splits it into words,
and runs the first one.
$ wc poem.txt
 3 14 72 poem.txt
$ wc -l poem.txt
3 poem.txt
```

Options pick a single count: `-l` lines, `-w` words, `-c` bytes and `-m` characters (which differ from bytes for letters like *é*). `wc -l` is by far the most used: "how many lines does this log have?" Give `wc` several files and it adds a `total` line.

## sort: putting lines in order

`sort` prints the lines of a file in order. It never changes the file itself. By default it compares lines as **text**, character by character, which gives a surprise with numbers:

```console verify=output
$ cd ~/lessons/text-tools
$ sort sizes.txt
100
1000
25
3
9
$ sort -n sizes.txt
3
9
25
100
1000
```

As text, `100` comes before `25` because the character `1` comes before `2`, just as *apple* comes before *banana*. `-n` (`--numeric-sort`) compares the numbers' values instead. `-r` (`--reverse`) turns any order round, so `sort -nr` puts the biggest number first.

> [!NOTE]
> In this container's language setting, `C.UTF-8`, text is sorted by character code: all capital letters come before all small letters, so `Zebra` sorts before `apple`. On a desktop with a language such as `en_GB.UTF-8`, `sort` mixes them in dictionary order instead.

### Sorting by a column

`staff.csv` has four comma-separated fields per line: name, department, age and city. Two options make `sort` look at one field:

- `-t ,` sets the field **separator** to a comma. Without `-t`, fields are separated by spaces and tabs.
- `-k 3` sets the **key**: sort on field 3. `-k 3,3` means "from field 3 *to* field 3", only that field. A plain `-k 3` runs from field 3 to the end of the line, which matters when two lines tie.

```console verify=output
$ cd ~/lessons/text-tools
$ sort -t , -k 3,3 -n staff.csv
Emma,Sales,25,Ghent
Ben,IT,28,Leeds
Ana,Sales,34,Lisbon
Dmitri,Finance,37,Riga
Chloe,IT,41,Paris
Femi,Finance,45,Lagos
$ sort -t , -k 2,2 -k 3,3nr staff.csv
Femi,Finance,45,Lagos
Dmitri,Finance,37,Riga
Chloe,IT,41,Paris
Ben,IT,28,Leeds
Ana,Sales,34,Lisbon
Emma,Sales,25,Ghent
```

The second command sorts by department, and *within* a department by age, oldest first: letters such as `n` and `r` after a key apply to that key only.

To save the result, `-o` names an output file: `sort -n -o sorted.txt sizes.txt`. It's even safe to give the same file twice to sort it in place.

::exercise[rank-the-scores]

## Pipes and uniq

`uniq` removes **adjacent** repeated lines, and `uniq -c` puts a count in front of each line. The catch is *adjacent*: `uniq` only compares each line with the one before it, so it's nearly always used on sorted input. That's the moment to meet the **pipe**, `|`.

A pipe connects two commands: the output of the command on its left becomes the input of the command on its right, without a file in between. `sort visitors.txt | uniq -c` sorts the list and hands the sorted lines straight to `uniq`:

```console verify=output
$ cd ~/lessons/text-tools
$ sort visitors.txt | uniq -c
      4 Belgium
      2 France
      1 Japan
      2 Spain
$ sort visitors.txt | uniq -c | sort -nr
      4 Belgium
      2 Spain
      2 France
      1 Japan
```

The second line adds one more step and sorts the counts, biggest first. *sort, uniq -c, sort -nr* is a classic pattern for "what occurs most often?". Plain `uniq visitors.txt`, without the sort, would have printed nearly every line, because the repeats aren't next to each other.

Pipes and the related redirections get a whole module in the Intermediate level. For now you need one more piece: `>` followed by a file name saves a command's output in that file instead of showing it.

```bash
sort visitors.txt | uniq -c > counts.txt
```

> [!WARNING]
> `>` empties the file before the command runs, so `sort list.txt > list.txt` leaves you with an empty file. Write to a new file, or use `sort -o`.

## cut: picking columns

`cut` prints selected parts of each line:

- `-d ,` sets the delimiter (the default is a tab) and `-f` picks fields: `-f 1`, `-f 1,4` or a range like `-f 2-3`.
- `-c` picks character positions instead, for example `-c 1-3`.

```console verify=output
$ cd ~/lessons/text-tools
$ cut -d , -f 1,4 staff.csv
Femi,Lagos
Ben,Leeds
Ana,Lisbon
Dmitri,Riga
Emma,Ghent
Chloe,Paris
$ cut -d , -f 2 staff.csv | sort | uniq -c
      2 Finance
      2 IT
      2 Sales
```

`cut` treats **every** delimiter as a field boundary. In a file where columns are lined up with several spaces, `cut -d ' '` sees empty fields between them and the numbering goes wrong. A space-separated log with exactly one space between fields, like a web server's access log, works fine.

::exercise[busiest-visitor]

## tr: translating characters

`tr` replaces characters one for one. Unlike the other tools in this lesson, it **only reads its input** and takes no file name, so you feed it through a pipe:

```console verify=output
$ echo 'Hello, World' | tr 'a-z' 'A-Z'
HELLO, WORLD
$ echo 'Hello, World' | tr -d ','
Hello World
$ echo 'too    many   spaces' | tr -s ' '
too many spaces
$ echo 'a,b,c' | tr ',' '\n'
a
b
c
```

- `tr 'a-z' 'A-Z'` maps each character of the first set to the matching one in the second: here, small letters to capitals.
- `-d` deletes the listed characters.
- `-s` *squeezes* runs of the same character into one, which also fixes the `cut` problem with lined-up columns.
- `'\n'` stands for the newline character, so the last example puts each item on its own line.

`tr` works on single characters, not words: `tr 'cat' 'dog'` turns every `c` into `d`, every `a` into `o` and every `t` into `g`. To replace whole words, you already know `:%s` in Vim, and the Intermediate level adds `sed`.

::exercise[extract-emails]

## What you learned

- `wc -l` counts lines; `wc` alone shows lines, words and bytes.
- `sort` orders lines as text; `-n` sorts numbers, `-r` reverses, and `-t` with `-k N,N` sorts on one field. `-o` saves the result.
- `uniq` only merges *adjacent* repeats, so sort first; `sort | uniq -c | sort -nr` finds what occurs most.
- `cut -d , -f N` picks fields, and `tr` translates, deletes (`-d`) or squeezes (`-s`) characters.
- `|` passes one command's output to the next, and `> file` saves it.
