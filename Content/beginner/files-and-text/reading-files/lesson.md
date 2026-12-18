# Reading files

On Linux, almost everything you need to look at is plain text: configuration in `/etc`, logs, scripts, notes. Reading those files quickly, without opening an editor and without risking a change, is a skill you'll use every day. This lesson gives you four tools, each suited to a different size and shape of file.

Your lesson folder, `~/lessons/reading-files`, already holds some sample files: a short web server log, a small config file, a support ticket queue, a long staff handbook and a week of backup logs.

## cat: print the whole file

`cat` prints a file's entire contents to the terminal. It's the right tool for short files:

```console verify=output
$ cd ~/lessons/reading-files
$ cat settings.conf
name = web01
port	= 8080
log_level = info
```

The name comes from *concatenate*: give `cat` several files and it prints them one after another, as if they were one.

Two options make `cat` more useful when something looks wrong:

- `-n` (`--number`) numbers every line, which helps when an error message says "line 2".
- `-A` (`--show-all`) makes invisible characters visible: a tab shows as `^I`, and the end of every line as `$`.

```console verify=output
$ cd ~/lessons/reading-files
$ cat -n settings.conf
     1	name = web01
     2	port	= 8080
     3	log_level = info
$ cat -A settings.conf
name = web01$
port^I= 8080   $
log_level = info$
```

The second line looked fine, but `cat -A` shows a tab after `port` and three spaces before the end of the line. Stray tabs and trailing spaces are a classic reason why a config file that *looks* right is rejected by a strict program.

> [!WARNING]
> `cat` dumps everything at once. On a file with thousands of lines, the start scrolls away before you can read it. And if you `cat` a binary file such as a program, the terminal can fill with garbage; type `reset` and press Return to restore it.

## head and tail: just the start or the end

Often you only need one end of a file. `head` prints the first 10 lines and `tail` prints the last 10. With `-n`, you choose how many:

```console verify=output
$ cd ~/lessons/reading-files
$ head -n 3 server.log
2026-03-02 08:00:01 INFO  web01 service started
2026-03-02 08:00:02 INFO  web01 listening on port 8080
2026-03-02 08:03:15 INFO  web01 GET /index.html 200
$ tail -n 2 server.log
2026-03-02 08:12:30 WARN  web01 disk usage at 85%
2026-03-02 08:15:00 INFO  web01 service stopping
```

Logs are written from top to bottom, so the newest entries are always at the end. That's why `tail` is the first thing most administrators run when something has just gone wrong.

`tail` has one more trick: a plus sign counts from the start instead of the end. `tail -n +11` means "from line 11 onwards", which is handy for skipping a header:

```console verify=output
$ cd ~/lessons/reading-files
$ tail -n +11 server.log
2026-03-02 08:12:30 WARN  web01 disk usage at 85%
2026-03-02 08:15:00 INFO  web01 service stopping
```

::exercise[third-ticket]

## less: read and search long files

For anything longer than a screen, use `less`. It's a *pager*: it shows one screen at a time, lets you move back and forth, and never changes the file. You've already used it, because `man` displays manual pages with `less`.

```bash
less ~/lessons/reading-files/handbook.txt
```

These keys get you around:

| Key | Action |
|---|---|
| Space or `f` | Forward one screen |
| `b` | Back one screen |
| Down arrow or `j` | Forward one line |
| Up arrow or `k` | Back one line |
| `g` | Go to the first line |
| `G` | Go to the last line |
| `/text` then Return | Search forward for *text* |
| `?text` then Return | Search backwards for *text* |
| `n` | Next match, in the same direction |
| `N` | Previous match, in the opposite direction |
| `h` | Help: every key `less` knows |
| `q` | Quit |

Searching is what makes `less` powerful. Type `/`, and the bottom line turns into a prompt; type a word and press Return, and `less` jumps forward to the next line that contains it and highlights every match. The search text is a *regular expression*, a pattern language you'll meet properly in the grep lesson; plain words simply match themselves.

Two options are worth knowing when you open a file:

- `less -N file` shows line numbers down the left edge.
- `less -i file` makes searches ignore case, as long as your search text is all lowercase.

> [!TIP]
> If the first match isn't the one you want, press `n` rather than typing the search again. `less` remembers the last search for you.

::exercise[search-with-less]

## tail -f: watch a file grow

A log that's being written right now keeps growing. `tail -f` (`--follow`) prints the last lines and then **keeps waiting**, printing each new line the moment it's added to the file. It never finishes on its own: press **Control-C** to stop watching.

You can see it work with a small demonstration. The first command starts a background loop that adds the time to `clock.log` every two seconds, five times. Don't worry about its syntax; you'll learn it in the Intermediate level. The second command follows the file:

```bash
for i in 1 2 3 4 5; do date >> ~/lessons/reading-files/clock.log; sleep 2; done &
tail -f ~/lessons/reading-files/clock.log
```

A new line appears every two seconds. Press Control-C when you've seen enough; that stops `tail`, not the file or the program writing it.

Real logs get *rotated*: the old file is renamed and a fresh one is started. Plain `tail -f` keeps following the renamed file. `tail -F` follows the **name** instead, and reopens it when a new file with that name appears, which is usually what you want for system logs.

> [!NOTE]
> `less` can follow a file too: press `F` while reading, and `less` keeps scrolling as new lines arrive. Press Control-C to stop following and carry on reading, then `q` to quit.

::exercise[end-of-the-log]

## What you learned

- `cat` prints whole files; `-n` numbers lines and `-A` reveals tabs and line ends.
- `head` and `tail` show the start and end of a file, 10 lines by default or `-n N`; `tail -n +N` starts at line N.
- `less` pages through long files, with `/` to search, `n` for the next match and `q` to quit.
- `tail -f` follows a growing file until you press Control-C, and `tail -F` survives log rotation.
