# Terminal multiplexing with tmux

One terminal, one shell: that gets tight quickly. You want an editor in one place, a log scrolling in another and a shell for commands in a third. And when you work on a remote server over SSH, a dropped connection kills everything you were running. **tmux**, a *terminal multiplexer*, solves both problems: it runs many shells inside one terminal, and it keeps them running when you leave.

## Server, sessions, windows and panes

tmux has a few layers, and it helps to know them before pressing any keys:

- The **tmux server** is a background process that owns all the shells running inside tmux. It starts automatically with your first tmux command and exits when the last session ends.
- A **session** is a named collection of windows. You **attach** a terminal to a session to work in it, and **detach** to leave it running in the background.
- A **window** fills the whole terminal, like a tab. Each window in a session has an index (0, 1, 2…) and a name.
- A **pane** is a rectangle inside a window, and each pane is its own terminal with its own shell. A window starts with one pane, and you split it to get more.

Because the shells belong to the server and not to your terminal, closing or losing the terminal doesn't end them.

## Starting tmux and the prefix key

Start a session called `work`:

```bash
tmux new -s work
```

The screen clears, a fresh shell appears, and a green **status line** at the bottom shows the session name in brackets and the list of windows.

Everything you type now goes to the shell inside tmux. To give a command to tmux itself, press the **prefix key** first: **Control-B**, then release it and press a command key. The tmux documentation writes this as `C-b d`: Control-B, then `d`.

| Keys | Action |
|---|---|
| `C-b d` | Detach from the session |
| `C-b c` | Create a new window |
| `C-b n` / `C-b p` | Next / previous window |
| `C-b 0` … `C-b 9` | Go to window 0 to 9 |
| `C-b ,` | Rename the current window |
| `C-b w` | Choose a window from a list |
| `C-b %` | Split the pane into left and right |
| `C-b "` | Split the pane into top and bottom |
| `C-b` arrow key | Move to the pane in that direction |
| `C-b o` | Go to the next pane |
| `C-b z` | Zoom the current pane to full size, and back |
| `C-b x` | Close the current pane (asks first) |
| `C-b [` | Scroll back through output (copy mode); `q` leaves it |
| `C-b ?` | List every key binding |

> [!TIP]
> Inside tmux, your terminal's own scrollback no longer shows a pane's history. Use `C-b [` and the arrow or Page Up keys to scroll back through a pane's output, then `q` to return.

## Detaching and reattaching

Press `C-b d`. You're back in your original shell, and tmux prints `[detached (from session work)]`. The session is still running; nothing inside it noticed. List the sessions with:

```bash
tmux ls
```

Each line shows a session's name, how many windows it has and when it was created. Return to a session with `attach` and `-t` for the target:

```bash
tmux attach -t work
```

Try it with something visible: start `top` inside the session, detach, wait a moment and reattach. `top` kept running the whole time. On a remote server this is the everyday use of tmux: start a long job inside tmux, detach, log out, and reattach later from anywhere.

::exercise[detached-session]

## Windows and panes from the command line

Every key binding runs an ordinary tmux command, and you can type those commands at a shell prompt too. `-d` creates a session without attaching to it, `-n` names a window, and `-t` picks the target, as `session:window`:

```console verify=output
$ tmux new-session -d -s demo -n editor
$ tmux new-window -t demo: -n logs
$ tmux split-window -h -t demo:logs
$ tmux list-windows -t demo -F '#{window_index}: #{window_name} (#{window_panes} panes)'
0: editor (1 panes)
1: logs (2 panes)
$ tmux list-sessions -F '#{session_name}: #{session_windows} windows, #{session_attached} attached'
demo: 2 windows, 0 attached
$ tmux kill-session -t demo
```

`-F` chooses what each line shows, using **formats** such as `#{window_name}`. `split-window -h` made the left/right split that `C-b %` makes; without `-h`, it splits top and bottom like `C-b "`. Finally, `kill-session` ended the session and every shell in it.

> [!NOTE]
> A session name given to `-t` also matches by its *beginning*: `-t dem` finds `demo`. Put `=` in front, as in `-t =demo`, to accept only an exact name, which is the safe choice in scripts.

Windows get their names automatically from the program running in them, unless you name them with `-n` or `C-b ,`.

::exercise[windows-and-panes]

## Ending sessions, and configuring tmux

- Leave the shell in a pane with `exit` and the pane closes; close the last pane and the window closes; close the last window and the session ends.
- `tmux kill-session -t name` ends one session from outside, and `tmux kill-server` ends them all.

New windows and panes run your shell as a **login shell**, so they read `~/.profile` and, through it, `~/.bashrc`, exactly like the app's terminal. tmux's own settings go in `~/.tmux.conf`, which it reads when the server starts. A popular first line is `set -g mouse on`, which lets you click panes and scroll with the mouse.

> [!LIMITATION]
> The prefix keys can only be practised in the live terminal, so no transcript here shows them. The checks look at the sessions, windows and panes that the tmux server reports, however you created them. Reset Lesson ends your tmux server and every session in it.

## What you learned

- The tmux server holds sessions; sessions hold windows; windows are split into panes, each with its own shell.
- Commands to tmux start with the prefix `C-b`: `d` detaches, `c` creates a window, `%` and `"` split panes.
- `tmux new -s name`, `tmux ls` and `tmux attach -t name` start, list and reattach sessions, which keep running while detached.
- Every key binding is also a command (`new-window`, `split-window`, `list-windows`, `kill-session`) that you can script.
