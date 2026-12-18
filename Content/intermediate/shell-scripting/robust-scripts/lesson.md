# Robust scripts

A script that works when you test it by hand isn't finished yet. Real scripts get called with the wrong arguments, meet files with spaces in their names, hit commands that fail halfway, and get interrupted with Control-C. In this lesson you'll make scripts that cope: they parse options properly, stop on errors, always clean up after themselves, and pass ShellCheck's inspection.

## Options with getopts

Unix commands take options before their arguments, like `-v` or `-s .old`, often bundled as `-vs.old`. The `getopts` builtin parses them for you, so you never have to write that logic yourself. Here's the pattern in a demo script from your lesson folder:

```console verify=output
$ cd ~/lessons/robust-scripts/demo
$ cat opts.sh
#!/bin/bash
# opts.sh [-v] [-n NAME] [FILE...]: how getopts reads options.
verbose=0
name=world
while getopts ':vn:' opt; do
    case $opt in
        v) verbose=1 ;;
        n) name=$OPTARG ;;
        :) echo "opts.sh: option -$OPTARG needs a value" >&2; exit 2 ;;
        \?) echo "opts.sh: unknown option -$OPTARG" >&2; exit 2 ;;
    esac
done
shift $(( OPTIND - 1 ))
echo "verbose=$verbose name=$name files=$*"
$ ./opts.sh -v -n Ada a.txt "b c.txt"
verbose=1 name=Ada files=a.txt b c.txt
$ ./opts.sh -vnAda a.txt
verbose=1 name=Ada files=a.txt
$ ./opts.sh -- -n
verbose=0 name=world files=-n
$ ./opts.sh -x; echo "exit status: $?"
opts.sh: unknown option -x
exit status: 2
$ ./opts.sh -n; echo "exit status: $?"
opts.sh: option -n needs a value
exit status: 2
```

How it works:

- The **option string** `':vn:'` lists the letters you accept. A colon *after* a letter, as in `n:`, means that option takes a value, which `getopts` puts in `OPTARG`.
- Each call of `getopts` puts the next option letter in `opt` and succeeds; at the first argument that isn't an option, or after `--`, it fails and the `while` loop ends.
- The colon at the **start** of the option string turns on *silent* error reporting: instead of printing its own messages, `getopts` sets `opt` to `?` for an unknown option and to `:` for a missing value, with the culprit letter in `OPTARG`. Your `case` handles them. (`?` is a glob that matches any one character, hence the backslash in `\?)`.)
- `OPTIND` is the index of the next argument to process. `shift $(( OPTIND - 1 ))` removes all the options, so `"$@"` holds just the remaining arguments.

`--` is the standard way to say "no more options", which is how a file called `-n` can be passed at all. Pass `--` on to commands like `cp` and `rm` too: `cp -- "$file" "$backup"`.

## Messages, usage and exit codes

Good scripts follow the same conventions as the commands around them:

- Write **errors and usage messages to standard error** (`>&2`), so they don't end up in a pipe or a file along with the real output.
- Exit with **0** on success, **1** for a failure, and **2** when the script was called wrongly, which is what `grep`, `ls` and the shell's own builtins do.
- Check the arguments **before doing anything**. A small `usage` function that prints how to call the script and exits with 2 keeps that tidy.

::exercise[backup-options]

## set -e: stop on errors, mostly

By default, bash carries on after a command fails. `set -e` (also `set -o errexit`) makes the script exit as soon as a command fails, which prevents the worst cascades, like deleting files in the wrong directory after a `cd` failed. But it has well-documented exceptions. The shell does **not** exit when the failing command is:

- part of the condition of an `if`, `while` or `until`;
- on the left of `&&` or `||` (only the last command of such a list counts);
- not the last command of a pipeline (unless `pipefail` is on);
- negated with `!`.

The first exception goes surprisingly far: inside a function called from an `if` condition, `set -e` is ignored *for the whole function*. And some commands fail when you don't expect them to:

```console verify=output
$ cd ~/lessons/robust-scripts/demo
$ cat errexit.sh
#!/bin/bash
# errexit.sh: where set -e does and doesn't stop a script.
set -e
check() {
    false
    echo "1. inside check, after false: still running"
}
if check; then echo "2. check was called by if, so set -e was off inside it"; fi
false || echo "3. false || ...: a failure on the left of || is allowed"
show() {
    local out=$(false)
    echo "4. local out=\$(false): the status of local hid the failure"
}
show
count=0
echo "5. about to run (( count++ )) with count=0"
(( count++ ))
echo "6. never printed"
$ ./errexit.sh; echo "exit status: $?"
1. inside check, after false: still running
2. check was called by if, so set -e was off inside it
3. false || ...: a failure on the left of || is allowed
4. local out=$(false): the status of local hid the failure
5. about to run (( count++ )) with count=0
exit status: 1
```

Step 4 is the `local` trap from the Functions lesson: the status of `local` replaced that of `$(false)`. Step 5 is the opposite surprise: `(( count++ ))` evaluates to the *old* value, 0, and `(( ))` returns 1 when its result is 0, so `set -e` killed the script for a perfectly fine increment. Write `(( count += 1 ))` or `count=$(( count + 1 ))` instead.

So treat `set -e` as a safety net, not as error handling: for commands that may fail, test them yourself, as in `cd "$dir" || exit 1`.

## set -u and pipefail

`set -u` (`set -o nounset`) makes expanding an unset variable an error, which catches typos that would otherwise silently expand to nothing:

```console verify=output
$ cd ~/lessons/robust-scripts/demo
$ cat nounset.sh
#!/bin/bash
# nounset.sh: set -u catches a typo in a variable name.
set -u
name=Ada
echo "Hello, $nmae"
echo "never printed"
$ ./nounset.sh; echo "exit status: $?"
./nounset.sh: line 5: nmae: unbound variable
exit status: 1
```

When a variable may legitimately be unset, such as an optional argument, give it a default: `${1-}` or `${1:-}` expands to nothing instead of failing. `"$@"` is always allowed, even when there are no arguments.

A pipeline's exit status is normally that of its **last** command, so a failure earlier in the pipeline goes unnoticed. `set -o pipefail` makes the pipeline fail if any part fails:

```console verify=output
$ bash -c 'false | true; echo "without pipefail: $?"; set -o pipefail; false | true; echo "with pipefail: $?"'
without pipefail: 0
with pipefail: 1
```

Together, these three make the classic first line after the shebang:

```text
#!/bin/bash
set -euo pipefail
```

> [!WARNING]
> With `pipefail`, a reader that stops early can make a pipeline fail: `grep -q` or `head -n 1` exit as soon as they have their answer, and the command writing into the pipe may then be killed by `SIGPIPE`. If that's a problem, let the reader consume everything, or test the pipeline's parts yourself with `PIPESTATUS`.

## trap: always clean up

A script that creates temporary files should remove them, however it ends. `trap 'commands' SIGNAL…` registers commands that bash runs when something happens. The most useful one is the pseudo-signal **`EXIT`**, which in bash fires whenever the script ends: at the last line, at an `exit`, because `set -e` stopped it, or when a signal such as `SIGINT` (Control-C) or `SIGTERM` terminates it.

```console verify=output
$ cd ~/lessons/robust-scripts/demo
$ cat cleanup.sh
#!/bin/bash
# cleanup.sh [fail|slow]: a temporary directory that is always removed.
set -euo pipefail
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"; echo "cleanup: removed the temporary directory" >&2' EXIT
echo "working in a temporary directory"
touch "$tmp/data"
case ${1-} in
    fail) false ;;
    slow) sleep 10 ;;
esac
echo "finished normally"
$ ./cleanup.sh
working in a temporary directory
finished normally
cleanup: removed the temporary directory
$ ./cleanup.sh fail; echo "exit status: $?"
working in a temporary directory
cleanup: removed the temporary directory
exit status: 1
$ timeout -s INT 1 ./cleanup.sh slow; echo "exit status: $?"
working in a temporary directory
cleanup: removed the temporary directory
exit status: 124
```

`mktemp -d` creates a new, empty directory with a unique name under `/tmp` and prints its path. In the last run, `timeout` sent `SIGINT` after one second, just like Control-C, and the cleanup still happened (124 is `timeout`'s way of saying it had to stop the command). Notice the trap's command is in **single quotes**: `$tmp` is expanded when the trap runs, not when it's set.

A few more things about traps:

- `trap 'commands' INT TERM` handles those signals yourself. If you trap them, end the trap with `exit`, or the script carries on after the interruption. Relying on the `EXIT` trap alone, as above, avoids that mistake.
- While bash waits for a foreground command, such as `sleep 10`, a trapped signal is handled only when that command finishes. Control-C reaches both, because the terminal sends it to the whole process group.
- `trap … ERR` runs whenever a command fails in a way that `set -e` would act on. With `set -E` (errtrace), functions inherit it too, which makes it a handy place to report *where* things went wrong:

```console verify=output
$ cd ~/lessons/robust-scripts/demo
$ cat on-error.sh
#!/bin/bash
# on-error.sh: report where a command failed.
set -eE
trap 'echo "error: line $LINENO exited with status $?" >&2' ERR
echo "step 1"
grep -q 'no such text' /etc/hostname
echo "step 2: never reached"
$ ./on-error.sh; echo "exit status: $?"
step 1
error: line 6 exited with status 1
exit status: 1
```

::exercise[temp-cleanup]

## ShellCheck: a second pair of eyes

**ShellCheck** is a static analyser for shell scripts: it reads your script without running it and points out bugs, fragile constructs and portability problems. It's installed here. Each finding has a code, like **SC2086**, and a page on the ShellCheck wiki explaining it:

```console verify=output exit=1
$ cd ~/lessons/robust-scripts/demo
$ cat copy-notes.sh
#!/bin/bash
# copy-notes.sh DIR: copy notes.txt into DIR.
backup_dir=$1
cp notes.txt $backup_dir
$ shellcheck copy-notes.sh

In copy-notes.sh line 4:
cp notes.txt $backup_dir
             ^---------^ SC2086 (info): Double quote to prevent globbing and word splitting.

Did you mean:
cp notes.txt "$backup_dir"

For more information:
  https://www.shellcheck.net/wiki/SC2086 -- Double quote to prevent globbing ...
```

SC2086 is the unquoted-variable problem from the expansion lesson: with a `backup_dir` of `my backups`, `cp` would get two destination arguments. ShellCheck exits with status 1 when it has findings and 0 when the script is clean, so it fits into automated checks. Some codes you'll meet often:

| Code | Meaning |
|---|---|
| SC2086 | Double quote to prevent globbing and word splitting. |
| SC2164 | Handle a failing `cd`, for example by adding `exit`. |
| SC2045 | Iterating over `ls` output is fragile. Use globs. |
| SC2006 | Use `$(…)` instead of legacy backticks. |
| SC2155 | Declare and assign separately to avoid masking return values. |

When a finding is a deliberate choice, a comment such as `# shellcheck disable=SC2086` on the line before silences it, and documents the decision for the next reader.

::exercise[shellcheck-clean]

## What you learned

- `getopts` parses options, including bundled ones and `--`; `shift $(( OPTIND - 1 ))` leaves the remaining arguments in `"$@"`.
- Errors go to standard error; exit with 0 for success, 1 for failure and 2 for wrong usage.
- `set -euo pipefail` stops on failing commands, unset variables and failing pipelines, but `set -e` has exceptions (conditions, `&&`/`||`, `local`, `(( ))`), so check important commands yourself.
- `trap '…' EXIT` cleans up however the script ends; `ERR`, `INT` and `TERM` traps handle failures and signals.
- `shellcheck script.sh` finds quoting bugs and fragile code before they bite. Look its codes up on the wiki.
