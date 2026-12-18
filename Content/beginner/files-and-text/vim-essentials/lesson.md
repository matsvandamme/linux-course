# Vim essentials

Vim is the editor you'll find on practically every Linux and Unix machine, from tiny containers to big servers. It descends from **vi**, an editor described by the POSIX standard and installed on nearly every Unix-like system, so knowing the basics means you can edit a file wherever you are. Vim has a reputation for being hard to quit. That's only because it works differently from other editors: once you understand its *modes*, it makes sense, and it becomes very fast.

On Ubuntu, `vi` is simply another name for Vim:

```console verify=output
$ readlink -f /usr/bin/vi
/usr/bin/vim.basic
```

## The emergency exit

Before anything else, learn how to get out. Whatever has happened, this always works:

1. Press **Esc** (twice doesn't hurt).
2. Type `:q!` and press Return.

That quits **without saving**, and the file stays as it was. Now you can experiment without fear.

## Modes: the big idea

Most editors have one mode: you type, and text appears. Vim has several, and the same key does different things in each:

| Mode | What keys do | How you get there | What the bottom line shows |
|---|---|---|---|
| **Normal** | Keys are commands: move, delete, copy, paste | Vim starts here; **Esc** brings you back | nothing special |
| **Insert** | Keys type text, like any editor | `i`, `a`, `o` and friends, from Normal mode | `-- INSERT --` |
| **Visual** | Movement keys select text | `v` (characters) or `V` (whole lines) | `-- VISUAL --` or `-- VISUAL LINE --` |
| **Command-line** | You type a command after a colon | `:` from Normal mode | the `:` and what you type |

The key insight: **you spend most of your time in Normal mode**, moving around and changing text with short commands, and you dip into Insert mode only to type new text. When you're unsure which mode you're in, press Esc: it always takes you back to Normal mode.

The common beginner mistake is to start typing straight away. In Normal mode every letter is a command, so typing *hello* moves the cursor (`h`, `l`), changes into Insert mode at the wrong place (`o`) and so on. If that happens, press Esc and then `u` a few times to undo.

### Into Insert mode

| Key | Starts inserting… |
|---|---|
| `i` | before the cursor |
| `a` | after the cursor (*append*) |
| `I` | at the start of the line |
| `A` | at the end of the line |
| `o` | on a new line below the current one (*open*) |
| `O` | on a new line above the current one |

## Saving and quitting

Commands that start with `:` are typed at the bottom of the screen; press Return to run them, or Esc to abandon them.

| Command | Action |
|---|---|
| `:w` | Write (save) the file |
| `:w name` | Write to another file called *name* |
| `:q` | Quit; refuses if there are unsaved changes |
| `:wq` | Write and quit |
| `:x` or `ZZ` | Write only if there are changes, then quit |
| `:q!` | Quit and throw away the changes |

If you try `:q` with unsaved changes, Vim refuses with:

```text
E37: No write since last change (add ! to override)
```

The `!` means "yes, I'm sure". After `:w`, Vim confirms with a line such as `"todo.txt" 4L, 77B written`: the file name, 4 lines and 77 bytes.

To open a file, give its name: `vim todo.txt`. If the file doesn't exist, Vim starts with an empty buffer and creates the file when you first write it.

::exercise[first-edit]

## Moving in Normal mode

Arrow keys work, but Vim's own movement keys keep your hands on the keyboard's home row:

| Key | Moves to |
|---|---|
| `h` `j` `k` `l` | left, down, up, right |
| `w` / `b` | start of the next / previous word |
| `e` | end of the word |
| `0` / `$` | start / end of the line |
| `^` | first non-blank character of the line |
| `gg` / `G` | first / last line of the file |
| `42G` or `:42` | line 42 |
| Control-F / Control-B | one screen forward / back |

Most movements take a **count** in front: `5j` moves down five lines and `3w` jumps three words. Vim shows the cursor's line and column in the bottom-right corner, and `:set number` shows line numbers down the side (`:set nonumber` hides them again).

## Operators: delete, yank and put

Here's where Vim gets powerful. Editing commands are built like little sentences: an **operator** (the verb) followed by a **motion** (where to apply it):

| Operator | Meaning |
|---|---|
| `d` | delete (Vim keeps the text, so this is really *cut*) |
| `y` | yank: copy |
| `c` | change: delete, then switch to Insert mode |

Combine them with any motion: `dw` deletes to the start of the next word, `d$` deletes to the end of the line, `dG` deletes to the end of the file, and `cw` replaces a word. Typing the operator twice works on the whole line, and a count repeats it:

| Command | Action |
|---|---|
| `x` | Delete the character under the cursor |
| `dd` | Delete (cut) the current line |
| `3dd` | Delete three lines |
| `D` | Delete to the end of the line, like `d$` |
| `yy` | Yank (copy) the current line |
| `3yy` | Yank three lines |
| `yw` | Yank to the start of the next word |
| `p` | Put (paste) after the cursor; whole lines go **below** the current line |
| `P` | Put before the cursor; whole lines go **above** the current line |
| `.` | Repeat the last change |

So moving a line is `dd`, then go to the new place, then `p` or `P`. Vim reports bigger changes at the bottom, for example `3 lines yanked` or `3 fewer lines`.

### Undo and redo

| Key | Action |
|---|---|
| `u` | Undo the last change; press again to go further back |
| Control-R | Redo what you undid |

Undo is generous: Vim remembers many levels of changes, so experimenting is safe.

> [!TIP]
> In Visual mode you select first and act second: press `V`, extend the selection with `j` or `k`, then press `d` to cut or `y` to copy the selected lines.

::exercise[delete-and-put]

## Searching

| Key | Action |
|---|---|
| `/text` then Return | Search forward for *text* |
| `?text` then Return | Search backwards |
| `n` | Next match, in the same direction |
| `N` | Next match, in the opposite direction |

When a search runs off the end of the file, Vim wraps round and tells you: `search hit BOTTOM, continuing at TOP`. If there's no match at all, you get `E486: Pattern not found`. These are the same keys `less` uses, so you've practised them already.

## Search and replace: :s

The substitute command replaces text. Its general shape is `:s/old/new/flags`:

| Command | Replaces |
|---|---|
| `:s/old/new/` | the first *old* on the current line |
| `:s/old/new/g` | every *old* on the current line (`g` for *global*) |
| `:%s/old/new/g` | every *old* in the whole file (`%` means *all lines*) |
| `:%s/old/new/gc` | every *old* in the file, asking for confirmation each time |

With the `c` flag, Vim highlights each match and asks; answer `y` to replace it, `n` to skip it, `a` to replace all the rest, or `q` to stop. Afterwards it reports what it did, for example `4 substitutions on 4 lines`.

The most common mistake is forgetting `g`: without it, `:%s` replaces only the **first** match on each line, so a line that contains the word twice keeps the second one.

> [!NOTE]
> The *old* part is a pattern, not just plain text: characters such as `.`, `*`, `[` and `^` have special meanings. You'll learn them in the grep lesson. For ordinary words and numbers, it works exactly as you'd expect.

::exercise[substitute-all]

## Swap files and crash recovery

While you edit `notes.txt`, Vim keeps your unsaved changes in a hidden **swap file** next to it, `.notes.txt.swp`. When you quit normally, Vim deletes it. If Vim is killed, the terminal disconnects or the machine crashes, the swap file stays behind, and the next time you open the file Vim stops with a warning. Shortened, it looks like this; the dates, host name and process ID will differ:

```text
E325: ATTENTION
Found a swap file by the name ".notes.txt.swp"
          owned by: learner   dated: Fri Dec 18 02:58:13 2026
         file name: ~learner/notes.txt
          modified: YES
         user name: learner   host name: linuxcourse
        process ID: 11
While opening file "notes.txt"
             dated: Fri Dec 18 02:58:12 2026

Swap file ".notes.txt.swp" already exists!
[O]pen Read-Only, (E)dit anyway, (R)ecover, (D)elete it, (Q)uit, (A)bort:
```

There are two possible reasons, and the warning helps you tell them apart:

- **Someone (maybe you, in another terminal) is still editing the file.** Then the process ID line ends in `(STILL RUNNING)` and the *Delete it* choice isn't offered. Press `Q` to quit and go and finish the other session first; editing in two places at once is how work gets lost.
- **An earlier session crashed.** If `modified:` says `YES`, the swap file holds changes that never reached the file. Press `R` to recover them, check the text, and save with `:w`.

After a recovery the swap file is still there, so the warning appears once more the next time you open the file. This time, press `D` to delete the old swap file. If `modified:` says `no`, nothing was lost and you can press `D` straight away.

## Learning more: vimtutor

This lesson covers what you need every day, but Vim rewards practice. Vim comes with an interactive tutorial that takes about 30 minutes:

```bash
vimtutor
```

It opens a *copy* of the tutorial text in Vim, so you can't break anything: you learn by editing the lessons themselves. When you want to look something up later, `:help` inside Vim opens the manual, and `:help dd` jumps straight to one command. `:q` closes the help window.

## What you learned

- Vim starts in Normal mode, where keys are commands; `i`, `a`, `o` enter Insert mode and Esc always takes you back.
- `:w` saves, `:q` quits, `:wq` does both, and `:q!` quits without saving.
- Move with `h j k l`, `w b`, `0 $` and `gg G`; operators like `d`, `y` and `c` combine with motions and counts, `p`/`P` put, `u` undoes and Control-R redoes.
- `/` searches, and `:%s/old/new/g` replaces every match in the file.
- A swap-file warning means either another session is open or one crashed: quit, or recover and then delete the swap file.
