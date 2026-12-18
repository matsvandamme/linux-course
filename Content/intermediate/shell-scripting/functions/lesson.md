# Functions

As scripts grow, the same few lines turn up again and again: check an argument, print an error, compute a value. A **function** gives such a block a name, so you can call it like a command. In this lesson you'll write functions that take arguments, keep their variables to themselves, and report success or failure the way every other command does.

## Defining and calling a function

Define a function with `name() { commands; }` and call it by its name, followed by arguments, exactly like a command. Inside, the arguments are `$1`, `$2`, … and `$#`, just as in a script:

```console verify=output
$ greet() { echo "Hello, ${1:-stranger}!"; }
$ greet world
Hello, world!
$ greet
Hello, stranger!
$ type greet
greet is a function
greet ()
{
    echo "Hello, ${1:-stranger}!"
}
```

On one line, the spaces after `{` and the `;` before `}` are required, because `{` and `}` are reserved words, not punctuation. In a script, you'd write it over several lines:

```text
#!/bin/bash
# die MESSAGE: print an error and stop the script.
die() {
    echo "error: $*" >&2
    exit 1
}

[[ -r $1 ]] || die "cannot read $1"
```

- bash also accepts `function name { … }`; the `name()` form is the portable one.
- A function must be **defined before it's called**, so scripts put their functions at the top.
- A function runs in the **current shell**, not in a new process. It can read and change the script's variables and current directory, and `$0` stays the script's name. While it runs, its arguments replace the script's own `$1`, `$2`, …, which come back when it returns.
- `exit` inside a function ends the whole script. To leave just the function, use `return`.

## Local variables

By default, every variable in bash is **global**: a function that sets `x` changes the caller's `x`. `local` creates a variable that belongs to the function call and disappears when it returns:

```console verify=output
$ x=global
$ keep() { local x=local; echo "inside keep: x=$x"; }
$ change() { x=changed; }
$ keep; echo "after keep: x=$x"
inside keep: x=local
after keep: x=global
$ change; echo "after change: x=$x"
after change: x=changed
```

bash's locals use **dynamic scoping**: a local variable is visible to the functions its function calls, too. `inner` sees `msg` only while `outer` is running:

```console verify=output
$ outer() { local msg="set in outer"; inner; }
$ inner() { echo "inner sees: ${msg:-nothing}"; }
$ outer
inner sees: set in outer
$ inner
inner sees: nothing
```

Make it a habit: **declare every variable inside a function `local`**, loop variables included. A function that quietly overwrites a variable called `file` or `i` in its caller makes for a miserable afternoon of debugging.

::exercise[max-function]

## Returning results: status and output

A function has two separate ways to hand something back, and they're easy to confuse:

- Its **return status**, 0 to 255, set by `return N` or, without `return`, by the last command it ran. It says *success or failure*, so the function works with `if`, `&&` and `||`.
- Its **output**, which the caller captures with `$( … )`. That's how you return *data*: a number, a name, a list.

```console verify=output
$ is_even() { (( $1 % 2 == 0 )); }
$ is_even 4 && echo "4 is even"
4 is even
$ is_even 7 || echo "7 is odd"
7 is odd
$ square() { echo $(( $1 * $1 )); }
$ area=$(square 7)
$ echo "area=$area"
area=49
$ big() { return 300; }; big; echo "status: $?"
status: 44
```

`is_even` needs no `return` at all: `(( … ))` is its last command, so its status becomes the function's. And `return 300` shows why a status is no place for data: it only keeps 8 bits, so 300 wraps around to 44.

> [!WARNING]
> `$( … )` runs the function in a **subshell**, a copy of the shell. Variables it sets there are lost, so a function called as `result=$(f)` can't also update a global counter. The same happens when a function is part of a pipeline, as in `echo x | f`.

::exercise[is-port]

## "$@", "$*" and shift

To pass all of a function's arguments on to another command, there are three spellings, and only one is usually right:

```console verify=output
$ show() { printf '[%s]\n' "$@"; }
$ pass_at() { show "$@"; }
$ pass_star() { show "$*"; }
$ pass_bare() { show $@; }
$ pass_at one "two words"
[one]
[two words]
$ pass_star one "two words"
[one two words]
$ pass_bare one "two words"
[one]
[two]
[words]
```

- `"$@"` passes every argument as a separate word, exactly as received. This is what you want almost always.
- `"$*"` joins all arguments into **one** word, separated by the first character of `IFS` (a space by default). It's meant for messages, like `echo "error: $*"` in `die` above.
- Unquoted `$@` or `$*` goes through word splitting and globbing, so `"two words"` falls apart.

`shift` discards `$1` and moves the remaining arguments down, which is the natural way to peel off leading arguments before handling "the rest":

```console verify=output
$ first_and_rest() { local first=$1; shift; echo "first=$first, then $# more: $*"; }
$ first_and_rest a b "c d"
first=a, then 2 more: b c d
```

> [!TIP]
> `local var=$(command)` hides the command's exit status: `$?` afterwards is the status of `local`, which is 0. When the status matters, declare first and assign on its own line: `local out; out=$(command)`. ShellCheck reports the combined form as warning SC2155.

::exercise[join-by]

## A library of functions

Functions you use in many scripts can live in a file of their own, a **library**, that each script loads with `source`. Because sourcing runs the file in the current shell, its function definitions stay available afterwards:

```bash
source ~/lessons/functions/lib.sh
max 3 9 2
```

A library should only define functions: no output, no `exit`, and no changes to the caller's options or variables when it's loaded. That's the same rule as for any file meant to be sourced.

## What you learned

- `name() { …; }` defines a function. It's called like a command, gets its own `$1`, `$2`, `$#` and `"$@"`, and runs in the current shell.
- `local` keeps a variable inside the function call (and the functions it calls). Use it for every variable.
- Return success or failure with the exit status (`return N`, 0 to 255), and data with output captured by `$( … )`.
- `"$@"` passes arguments on intact, `"$*"` joins them into one string, and `shift` drops the first one.
