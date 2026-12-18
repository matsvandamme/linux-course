# Editing with nano

Sooner or later you'll need to change a file: fix a setting in a config file, jot down a note, correct a script. On a server there's no mouse-driven text editor, so you edit inside the terminal. **nano** is the friendliest terminal editor: what you type goes straight into the file, and the most important keys are always listed at the bottom of the screen. It's also Ubuntu's default: on this system, the generic `editor` command opens nano.

## Opening a file

Give `nano` the name of the file to edit:

```bash
nano ~/lessons/editing/shopping.txt
```

If the file doesn't exist yet, nano opens an empty buffer and shows `[ New File ]` at the bottom. Nothing is created on disk until you save.

The screen has four parts:

- The **title bar** at the top shows nano's version and the file name. An asterisk, `*`, appears after the name as soon as you've changed something that isn't saved yet.
- The **editing area** shows the file. Move with the arrow keys and just type: there are no modes to think about.
- The **status line**, third from the bottom, shows messages such as `[ Read 6 lines ]` and asks you questions.
- The **help lines** at the bottom list the most common shortcuts.

## Reading the shortcuts

nano writes its shortcuts in a compact notation:

- `^` means the **Control** key: `^X` is Control-X.
- `M-` means the **Meta** key, which is usually **Alt**: `M-U` is Alt-U.

> [!TIP]
> On a Mac keyboard, Alt (Option) often types special characters instead of acting as Meta. Every `M-` shortcut also works as **Esc, then the key**: press and release Esc, then press U for `M-U`. Likewise, pressing Esc twice followed by a key gives the Control version.

## Saving and leaving

| Keys | Action |
|---|---|
| `^S` | Save the file under its current name, without asking |
| `^O` | *Write Out*: asks for the file name first; press Return to keep it, or type a new name to save a copy |
| `^X` | Exit. If there are unsaved changes, nano asks *Save modified buffer?* |

When you press `^X` with unsaved changes, answer `Y` to save, then press Return to confirm the file name. Answer `N` to throw the changes away, or press `^C` to cancel and keep editing. After a save, the status line confirms it, for example `[ Wrote 6 lines ]`.

nano always ends the file with a newline character when it saves, which is what Linux tools expect of a text file.

::exercise[fix-the-typos]

## Moving around

Arrow keys, Page Up and Page Down work as you'd expect. A few more keys save time in longer files:

| Keys | Action |
|---|---|
| `^A` / `^E` | Start / end of the current line |
| `^Y` / `^V` | One screen up / down |
| `M-\` / `M-/` | First / last line of the file |
| `^/` or `M-G` | Go to a line number (then type it and press Return) |
| `^C` | Show where the cursor is: line, column and character |
| `M-N` | Turn line numbers on or off |

You can also open a file with the cursor already on a given line, which is handy when an error message names a line number:

```bash
nano +5 ~/lessons/editing/deploy.conf
```

## Cut, copy, paste and undo

nano works with whole lines by default:

| Keys | Action |
|---|---|
| `^K` | Cut the current line |
| `M-6` | Copy the current line |
| `^U` | Paste what you cut or copied, at the cursor |
| `M-U` | Undo |
| `M-E` | Redo |

To move a line, cut it with `^K`, put the cursor at the **start** of the line it should go above, and paste with `^U`. If the cursor is in the middle of a line, the pasted text splits that line in two.

Pressing `^K` several times in a row collects all those lines together, so you can move a whole block in one go. Any cursor movement in between makes the next `^K` start a fresh cut, replacing what was in the cut buffer.

To work with part of a line, set the **mark** with `M-A` (or `^6`), move the cursor to select text, then cut it with `^K` or copy it with `M-6`.

::exercise[move-a-line]

## Search and replace

| Keys | Action |
|---|---|
| `^W` | *Where Is*: search forward |
| `M-W` | Find the next match |
| `^Q` | Search backwards |
| `^\` or `M-R` | Replace |

Press `^W`, type the text and press Return: the cursor jumps to the next match. Searches ignore upper and lower case by default; while the `Search:` prompt is open, `M-C` switches to case-sensitive searching.

Replacing asks three questions on the status line:

1. `Search (to replace):` type the text to find and press Return.
2. `Replace with:` type the new text and press Return.
3. `Replace this instance?` for each match, press `Y` to replace it, `N` to skip it, `A` to replace **all** the remaining matches at once, or `^C` to stop.

nano then reports how many it changed, for example `[ Replaced 6 occurrences ]`. Remember to save afterwards: replacing changes the buffer, not the file on disk.

::exercise[replace-everywhere]

## Help, and a few useful facts

- `^G` opens nano's built-in help, with every shortcut. `^X` closes it again.
- To edit a system file, such as one in `/etc`, you need administrator rights: `sudo nano /etc/hosts`. Without them, nano opens the file but warns `File '/etc/hosts' is unwritable`, and saving fails with `Permission denied`.
- Ubuntu turns on nano's `locking` setting in `/etc/nanorc`. While you edit `shopping.txt`, nano keeps a small lock file called `.shopping.txt.swp` next to it, and if someone opens the same file a second time, nano warns *File shopping.txt is being edited* and asks whether to open it anyway. The lock file disappears when you exit.

## What you learned

- `nano file` opens or creates a file; `^` means Control and `M-` means Alt, or Esc followed by the key.
- `^S` saves, `^O` saves under a name you choose, and `^X` exits, asking about unsaved changes.
- `^K` cuts lines, `M-6` copies, `^U` pastes, and `M-U` / `M-E` undo and redo.
- `^W` searches and `^\` replaces, with `A` to replace every match.
