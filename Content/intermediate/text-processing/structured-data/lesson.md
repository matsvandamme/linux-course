# Structured data: CSV, columns and JSON

Much of the text you process isn't free-form: it's **records with fields**. Exports from spreadsheets and databases come as CSV, commands print aligned columns, and web APIs answer in JSON. Coreutils has small tools that treat lines as records, `sort`, `cut`, `join`, `comm` and `paste`, and `jq` does the same for JSON. In this lesson you'll combine them, and learn where plain text tools stop being safe. The practice files are in `~/lessons/structured-data`.

## Sorting by a field: sort -t -k

`sort` compares whole lines unless you give it a **key**. `-t,` sets the field separator to a comma, and `-k2,2` means "the key starts at field 2 and ends at field 2". Add `n` for a numeric comparison and `r` to reverse:

```console verify=output
$ cd ~/lessons/structured-data
$ cat staff.csv
bob,30,Ghent
alice,9,Antwerp
carol,100,Brussels
dave,30,Antwerp
$ sort -t, -k2,2n staff.csv
alice,9,Antwerp
bob,30,Ghent
dave,30,Antwerp
carol,100,Brussels
$ sort -t, -k2,2 staff.csv
carol,100,Brussels
bob,30,Ghent
dave,30,Antwerp
alice,9,Antwerp
$ sort -t, -k3,3 -k1,1 staff.csv
alice,9,Antwerp
dave,30,Antwerp
carol,100,Brussels
bob,30,Ghent
```

Without `n`, `100` sorts before `9`, because the comparison is character by character. The last command sorts by city and, for equal cities, by name. Write `-k2,2` rather than `-k2`: on its own, `-k2` means "from field 2 to the **end of the line**", which is rarely what you want.

## Picking fields: cut or awk

`cut -d, -f` prints selected fields. It's fast and simple, but it always prints the fields in their original order. `awk` can reorder them, and do arithmetic on the way:

```console verify=output
$ cd ~/lessons/structured-data
$ cut -d, -f3,1 staff.csv
bob,Ghent
alice,Antwerp
carol,Brussels
dave,Antwerp
$ awk -F, '{ print $3 ": " $1 }' staff.csv
Ghent: bob
Antwerp: alice
Brussels: carol
Antwerp: dave
```

### Why naive CSV parsing breaks

Real CSV allows a comma *inside* a field, as long as the field is in double quotes. Neither `cut` nor `awk -F,` knows about quotes, so they split in the wrong place:

```console verify=output
$ cd ~/lessons/structured-data
$ cat people.csv
name,city,age
"Smith, Anna",Ghent,34
Bob,Leuven,29
$ cut -d, -f2 people.csv
city
 Anna"
Leuven
$ awk -F, '{ print $3 }' people.csv
age
Ghent
29
```

Every field after the quoted comma is off by one, and nothing warns you. `gawk` can describe what a field *looks like* instead of what separates fields, with its `FPAT` variable: a field is either a run of non-commas or a quoted string.

```console verify=output
$ cd ~/lessons/structured-data
$ gawk -v FPAT='[^,]*|"[^"]*"' '{ print $2 }' people.csv
city
Ghent
Leuven
```

That handles this file, but not every corner of CSV (a quote inside a quoted field is written as `""`, for example). Use `cut` and `awk -F,` only on CSV you know is simple, such as files you generated yourself; for anything else, use a tool with a real CSV parser.

## join: combining two files on a key

`join` is a database join for text files: for each pair of lines with the same **join field**, by default the first, it prints the key, the rest of the first line and the rest of the second. Both files must be **sorted on the join field**, because `join` walks through them side by side, like merging two sorted card decks. Give it unsorted input and it complains:

```console verify=output exit=1
$ cd ~/lessons/structured-data
$ join -t, users.csv purchases.csv > /dev/null
join: users.csv:2: is not sorted: u01,alice
join: purchases.csv:4: is not sorted: u01,cable
join: input is not in sorted order
```

The redirection hides the output, which would be incomplete: `join` has already missed pairs by then. Sort first, then join:

```console verify=output
$ cd ~/lessons/structured-data
$ sort users.csv > users.sorted
$ sort purchases.csv > purchases.sorted
$ join -t, users.sorted purchases.sorted
u01,alice,cable
u01,alice,phone
u02,bob,laptop
u03,carol,desk
$ join -t, -v 1 users.sorted purchases.sorted
u04,dave
$ join -t, -v 2 users.sorted purchases.sorted
u09,chair
$ join -t, -o 2.2,1.2 users.sorted purchases.sorted
cable,alice
phone,alice
laptop,bob
desk,carol
```

| Option | Meaning |
|---|---|
| `-t,` | fields are separated by commas, in the input and the output |
| `-1 N`, `-2 N` | join on field N of file 1 or file 2 instead of field 1 |
| `-a 1` | also print lines of file 1 that have no partner |
| `-v 1` | print *only* lines of file 1 that have no partner |
| `-o 2.2,1.2` | choose the output fields: file.field |

> [!NOTE]
> `sort` and `join` compare text using the locale's collation rules, so sort and join in the same locale. If you change `LC_ALL` for one, change it for both.

::exercise[join-orders]

## comm: what's in one list, the other, or both

`comm` compares two **sorted** files line by line and prints three columns: lines only in the first file, lines only in the second, and lines in both. Columns are separated by tabs; `cat -T` shows each tab as `^I`:

```console verify=output
$ cd ~/lessons/structured-data
$ comm monday.txt tuesday.txt | cat -T
alice
^I^Ibob
^I^Icarol
^Idave
erin
$ comm -12 monday.txt tuesday.txt
bob
carol
$ comm -23 monday.txt tuesday.txt
alice
erin
```

The options *suppress* columns: `-1`, `-2` and `-3` hide columns one, two and three. So `-12` leaves only the lines common to both files, and `-23` only the lines unique to the first. Like `join`, `comm` needs sorted input; when your lists aren't sorted, sort them on the way in with process substitution: `comm -23 <(sort a.txt) <(sort b.txt)`.

::exercise[missing-users]

## paste and column

`paste` is the opposite of `cut`: it joins files **side by side**, line by line, with a tab between them by default. `-d` picks the delimiter, and `-s` pastes all lines of one file into a single line:

```console verify=output
$ cd ~/lessons/structured-data
$ paste -d, monday.txt tuesday.txt
alice,bob
bob,carol
carol,dave
erin,
$ seq 5 | paste -sd+
1+2+3+4+5
$ seq 5 | paste -sd+ | bc
15
```

`column -t` from util-linux turns separated data into an aligned table for reading. `-s,` says the input is separated by commas, and `-N` names the columns:

```console verify=output
$ cd ~/lessons/structured-data
$ column -t -s, -N name,age,city staff.csv
name   age  city
bob    30   Ghent
alice  9    Antwerp
carol  100  Brussels
dave   30   Antwerp
```

`column` output is for humans; keep the CSV for further processing.

## JSON with jq

JSON nests objects and arrays, so line-based tools can't parse it reliably. `jq` is a small language for JSON: a **filter** takes JSON in and produces JSON out, and filters are chained with `|`, like a shell pipeline.

```console verify=output
$ cd ~/lessons/structured-data
$ jq '.[0]' hosts.json
{
  "name": "web1",
  "role": "web",
  "cpus": 2,
  "tags": [
    "prod",
    "eu"
  ],
  "ip": "10.0.0.11"
}
$ jq '.[0].name' hosts.json
"web1"
$ jq -r '.[].name' hosts.json
web1
web2
db1
test1
$ jq 'length' hosts.json
4
```

| Filter | Meaning |
|---|---|
| `.` | the whole input |
| `.name` | the `name` field of an object |
| `.[0]` | the first element of an array |
| `.[]` | every element of an array, one after another |
| `a | b` | feed each output of `a` into `b` |

`jq` prints JSON, so strings come out in quotes. `-r` (`--raw-output`) prints strings without them, which is what you want when the next step is a shell command.

### Selecting and building

`select(condition)` passes its input through when the condition is true and drops it otherwise. Curly braces build a new object, and square brackets collect results into an array. `-c` prints each result on one line:

```console verify=output
$ cd ~/lessons/structured-data
$ jq -r '.[] | select(.cpus >= 4) | .name' hosts.json
web2
db1
$ jq -r '.[] | select(.role == "web" and (.tags | contains(["prod"]))) | .name' hosts.json
web1
web2
$ jq -c '.[] | {host: .name, ip}' hosts.json
{"host":"web1","ip":"10.0.0.11"}
{"host":"web2","ip":"10.0.0.12"}
{"host":"db1","ip":"10.0.0.21"}
{"host":"test1","ip":"10.0.9.5"}
$ jq -c '[.[] | select(.role == "db") | .name]' hosts.json
["db1"]
$ jq -r --arg r web '.[] | select(.role == $r) | "\(.name) \(.ip)"' hosts.json
web1 10.0.0.11
web2 10.0.0.12
test1 10.0.9.5
```

- `{host: .name, ip}` builds an object with a renamed field `host` and the field `ip` under its own name; `{ip}` is shorthand for `{ip: .ip}`.
- `"\(.name) \(.ip)"` is string interpolation: the result of each `\(…)` is put into the string.
- `--arg r web` makes the shell value available as `$r` inside the filter. It's the safe way to pass variables, instead of pasting them into the quoted filter.

::exercise[select-servers]

## What you learned

- `sort -t, -k2,2n` sorts by one field; `cut` selects fields in file order, `awk -F,` can reorder and compute.
- Splitting on commas breaks on quoted CSV fields; use such tools only on simple CSV.
- `join` and `comm` need input sorted on the key; `join` pairs lines, and `comm`'s three columns are "only in 1", "only in 2" and "in both".
- `paste` puts files side by side and `column -t` aligns a table for reading.
- `jq` filters JSON: `.field`, `.[]`, `select()`, object construction, and `-r` for raw strings.
