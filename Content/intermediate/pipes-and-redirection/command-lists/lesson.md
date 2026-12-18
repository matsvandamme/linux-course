# Combining commands

Pipes join commands by their data. This lesson joins them by their **results**: run this, and then that only if it worked, or something else if it didn't. The glue is the exit status that every command leaves behind. You'll also learn the two ways to group commands, and why a `cd` inside parentheses doesn't stick.

## Exit statuses

Every command finishes with an **exit status**, a number from 0 to 255. **0 means success**; anything else means some kind of failure, and the command's manual page usually says which number means what. bash keeps the status of the most recent command in `$?`:

```console verify=output
$ true; echo "exit: $?"
exit: 0
$ false; echo "exit: $?"
exit: 1
$ ls /nope; echo "exit: $?"
ls: cannot access '/nope': No such file or directory
exit: 2
```

`true` and `false` exist only to succeed and fail. A few statuses are set by bash itself:

```console verify=output
$ nosuchcommand; echo "exit: $?"
bash: nosuchcommand: command not found
exit: 127
$ /etc/hostname; echo "exit: $?"
bash: /etc/hostname: Permission denied
exit: 126
```

- **127**: the command wasn't found.
- **126**: it was found but couldn't be executed, here because `/etc/hostname` isn't an executable file.
- **128 + N**: the command was killed by signal N, like the 141 (128 + SIGPIPE's 13) you saw in the pipes lesson.

`$?` is overwritten by every command, including `echo`, so read it straight away or save it in a variable: `status=$?`.

## Sequencing with ;

`;` separates commands that run one after the other, whatever happens. A newline does the same, which is why each line of a script runs in turn:

```console verify=output
$ false; echo "this still runs"
this still runs
```

The status of the whole list is the status of the last command that ran.

## AND and OR lists: && and ||

`a && b` runs `b` **only if** `a` succeeded. `a || b` runs `b` **only if** `a` failed:

```console verify=output
$ grep -q '^root:' /etc/passwd && echo "root has an account"
root has an account
$ grep -q '^nobodyhere:' /etc/passwd || echo "no such account"
no such account
```

`grep -q` prints nothing and only sets its status: 0 when it finds a match, 1 when it doesn't. That makes it a perfect test for `&&` and `||`.

This is called **short-circuit evaluation**: once the outcome is decided, the rest isn't run at all. Typical uses:

- `mkdir -p build && cd build`: only enter the directory if it could be created.
- `cd /some/dir || exit 1`: in a script, stop rather than carry on in the wrong place.
- `./configure && make && make install`: each step only if all the previous ones worked.

When the right-hand side of `&&` is skipped, the list's status is the status of the command that failed, so a script can still tell that something went wrong:

```console verify=output
$ grep -q '^nobodyhere:' /etc/passwd && echo "found"; echo "exit: $?"
exit: 1
```

::exercise[deploy-chain]

## a && b || c is not if/else

`&&` and `||` have **equal precedence** and are evaluated left to right, so `a && b || c` means `(a && b) || c`. It's tempting to read it as "if `a` then `b` else `c`", but `c` runs whenever **`a` or `b`** fails:

```console verify=output
$ true && false || echo "c ran"
c ran
```

Here's how that bites in practice:

```console verify=output
$ [ -d /etc ] && ls /etc/no-such-file || echo "/etc does not exist?"
ls: cannot access '/etc/no-such-file': No such file or directory
/etc does not exist?
```

`/etc` certainly exists. The test succeeded, then `ls` failed, and that failure triggered the "else" branch, which then printed something false. `a && b || c` is only safe when `b` can't fail, like an `echo`. When you really mean if/else, write it:

```bash
if [ -d /etc ]; then
    ls /etc/no-such-file
else
    echo "/etc does not exist"
fi
```

## Negation: !

`!` before a command (or a whole pipeline) inverts its status: 0 becomes 1, and any failure becomes 0.

```console verify=output
$ ! true; echo "exit: $?"
exit: 1
$ ! grep -q '^nobodyhere:' /etc/passwd && echo "nobodyhere is free"
nobodyhere is free
```

`!` must be followed by a space. At the interactive prompt, `!` directly followed by text means **history expansion** (`!grep` re-runs your last `grep` command), which is not what you want here.

## Grouping in the current shell: { }

Braces group several commands into one unit, and the group runs **in the current shell**. The main reason to group is to treat several commands as one, for a single redirection or a single `&&` or `||`:

```console verify=output
$ cd ~/lessons/command-lists
$ { echo "== files =="; ls site; } > group-demo.txt
$ cat group-demo.txt
== files ==
about.html
css
index.html
```

One redirection collected the output of both commands, and the file was opened only once. The syntax is fussy because `{` and `}` are reserved words, not operators:

- there must be a space after `{`;
- the last command must end with `;` or a newline before `}`.

`{ echo hi }` doesn't work: bash keeps waiting for the closing brace, because here `}` is just another argument to `echo`.

A common use in scripts is a multi-command "or else":

```bash
cd /srv/app || { echo "cannot enter /srv/app" >&2; exit 1; }
```

Because the group runs in the current shell, variable assignments and `cd` inside it last:

```console verify=output
$ x=1; { x=2; }; echo "x=$x"
x=2
```

::exercise[grouped-report]

## Grouping in a subshell: ( )

Parentheses also group commands, but they run them in a **subshell**: a separate child process that starts as a copy of the current shell. Whatever the commands change, the variables, the current directory, shell options, disappears with the child when it exits:

```console verify=output
$ cd ~/lessons/command-lists
$ pwd; (cd /tmp; pwd); pwd
/home/learner/lessons/command-lists
/tmp
/home/learner/lessons/command-lists
$ x=1; (x=2); echo "x=$x"
x=1
```

You can check that it's another process. `$$` is the shell's process ID, and in a subshell it deliberately keeps the parent's value; `$BASHPID` always holds the ID of the process actually running:

```console verify=output
$ [ "$BASHPID" = "$$" ] && echo "same process"
same process
$ ( [ "$BASHPID" != "$$" ] && echo "subshell: a different process" )
subshell: a different process
```

That isolation is a feature. `(cd somewhere && do-something)` works in another directory without moving you, and an `exit` inside the parentheses only ends the subshell. Parentheses are operators, so unlike braces they don't need spaces or a final `;`. The cost is an extra process, which only matters in tight loops.

| | `{ list; }` | `( list )` |
|---|---|---|
| Runs in | the current shell | a child process (subshell) |
| `cd`, variables, options | persist afterwards | are lost afterwards |
| `exit` inside | exits your shell or script | exits only the subshell |
| Syntax | spaces and a final `;` required | no extra spaces needed |

::exercise[subshell-archive]

## What you learned

- Every command returns an exit status in `$?`: 0 is success; 127, 126 and 128 + N come from the shell.
- `;` always runs the next command, `&&` only after success, `||` only after failure, and `!` inverts a status.
- `a && b || c` runs `c` when `a` **or** `b` fails, so use `if` when you mean if/else.
- `{ list; }` groups commands in the current shell, for example to redirect them together; changes persist.
- `( list )` runs them in a subshell, so `cd` and variable changes inside don't affect your shell.
