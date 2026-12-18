# Pipes and filters

Unix tools are small on purpose. `sort` sorts, `uniq` merges duplicates, `wc` counts, and none of them knows the others exist. The pipe, `|`, is what lets you snap them together into something none of them can do alone. In this lesson you'll see what the kernel does when you type `|`, build real pipelines step by step, and learn how to tell when one stage of a pipeline has quietly failed.

## What | really does

`cmd1 | cmd2` connects the standard output of `cmd1` to the standard input of `cmd2`. To do that, the shell asks the kernel for a **pipe**: a buffer in kernel memory with a write end and a read end, each reached through a file descriptor. The shell then starts *both* commands, with descriptor 1 of the first pointing at the write end and descriptor 0 of the second pointing at the read end.

You can see the pipe from inside each command. Descriptors that point at a pipe read as `pipe:[number]`:

```console verify=output
$ readlink /proc/self/fd/1 | cut -d: -f1
pipe
$ echo hello | readlink /proc/self/fd/0 | cut -d: -f1
pipe
```

The pipe(7) manual page describes the rules the kernel enforces:

- The pipe is a **byte stream**: no messages or lines, just bytes in order.
- A reader on an **empty** pipe waits until data arrives. A writer to a **full** pipe waits until the reader makes room. On Linux a pipe holds 16 pages by default, which is 64 KiB with the usual 4 KiB pages.
- When every write end has been closed, the reader gets **end-of-file**. That's how `sort` knows its input is finished.

Each command in a pipeline is a **separate process**, and they all run **at the same time**. Data flows through as it's produced, a buffer at a time, rather than one command finishing before the next starts. You can feel it with `time`:

```bash
time (sleep 2 | sleep 2)
```

The `real` line says about 2 seconds, not 4, because both `sleep`s ran side by side.

> [!NOTE]
> Because each stage is its own process, a variable set inside a pipeline stage doesn't survive it: `echo hi | read word` sets `word` in a child process that exits straight away. The here-docs lesson shows how to get around that.

## Filters

A **filter** is a program that reads standard input, transforms it, and writes standard output. Most text tools behave as filters when you don't give them a file name: `sort`, `uniq`, `cut`, `tr`, `grep`, `head`, `tail`, `wc`.

Your lesson folder has a small log of who visited which page, `visits.txt`, one visit per line. Who visits most? Build the answer one stage at a time, looking at the output after each step. First, `cut` keeps only the first field (`-f1`) of each line, splitting at spaces (`-d' '`):

```console verify=output
$ cd ~/lessons/pipes
$ cut -d' ' -f1 visits.txt
bob
dave
bob
alice
bob
carol
dave
bob
alice
dave
bob
```

`uniq -c` counts runs of identical lines, but it only merges lines that are **next to each other**. So sort first:

```console verify=output
$ cd ~/lessons/pipes
$ cut -d' ' -f1 visits.txt | sort | uniq -c
      2 alice
      5 bob
      1 carol
      3 dave
```

Now sort those lines by the number: `-n` compares numerically and `-r` reverses, so the biggest comes first. Then `head -n 2` keeps the top two:

```console verify=output
$ cd ~/lessons/pipes
$ cut -d' ' -f1 visits.txt | sort | uniq -c | sort -rn
      5 bob
      3 dave
      2 alice
      1 carol
$ cut -d' ' -f1 visits.txt | sort | uniq -c | sort -rn | head -n 2
      5 bob
      3 dave
```

That's the everyday rhythm of pipelines: add one stage, look at the result, add the next. Only when it's right do you put `> file` at the end.

> [!TIP]
> If you forget the first `sort`, `uniq -c` still runs, but every count is `1` or `2` because equal names are rarely adjacent. When `uniq` seems to do nothing, check that its input is sorted.

::exercise[top-three]

## Saving a copy on the way: tee

`tee` is named after the T-shaped pipe fitting. It copies its standard input to standard output **and** to each file you name, so you can keep an intermediate result without breaking the pipeline:

```console verify=output
$ cd ~/lessons/pipes
$ cut -d' ' -f2 visits.txt | sort -u | tee pages.txt | wc -l
4
$ cat pages.txt
/about.html
/blog.html
/contact.html
/index.html
```

`sort -u` sorts and keeps one copy of each line. `tee pages.txt` saved that list and passed the same lines on to `wc -l`, which counted them. `tee -a` appends instead of overwriting.

`tee` also solves a puzzle that catches everyone sooner or later. This fails, even with `sudo`:

```console verify=output
$ sudo echo "hello" > /etc/motd-demo; echo "exit: $?"
bash: /etc/motd-demo: Permission denied
exit: 1
```

The redirection is done by *your* shell, running as you, before `sudo` even starts. `sudo` only elevates `echo`, which doesn't need it. The fix is to let a privileged process open the file, and `tee` is a program that opens files:

```bash
echo "hello" | sudo tee /etc/motd-demo > /dev/null
```

The `> /dev/null` just stops `tee` from also printing the line to your screen.

::exercise[tee-snapshot]

## Why head ends a pipeline: SIGPIPE

`yes` prints `y` forever. Yet this finishes instantly:

```console verify=output
$ yes | head -n 3
y
y
y
```

Once `head` has printed three lines it exits, and that closes the only read end of the pipe. The next time `yes` writes, the kernel sees a pipe with no reader and sends `yes` the signal **SIGPIPE** (*broken pipe*), whose default action is to terminate the process. That's how a pipeline stops early without anyone killing anything by hand.

## The exit status of a pipeline

A pipeline's exit status is the status of its **last** command. Every other stage can fail without the pipeline noticing:

```console verify=output
$ cd ~/lessons/pipes
$ grep ERROR missing.log | sort; echo "exit: $?"
grep: missing.log: No such file or directory
exit: 0
```

`grep` failed with status 2, but `sort` happily sorted nothing and exited 0. bash records every stage's status in the array `PIPESTATUS`. Read it **immediately**, because the next command replaces it:

```console verify=output
$ cd ~/lessons/pipes
$ grep ERROR missing.log | sort; echo "${PIPESTATUS[@]}"
grep: missing.log: No such file or directory
2 0
$ yes | head -n 3 > /dev/null; echo "${PIPESTATUS[@]}"
141 0
```

`141` is how bash reports "killed by a signal": 128 plus the signal number, and SIGPIPE is signal 13.

### pipefail

`set -o pipefail` changes the rule: the pipeline's status becomes that of the **last command that failed**, or 0 if all succeeded:

```console verify=output
$ cd ~/lessons/pipes
$ set -o pipefail
$ grep ERROR missing.log | sort; echo "exit: $?"
grep: missing.log: No such file or directory
exit: 2
$ yes | head -n 1; echo "exit: $?"
y
exit: 141
$ set +o pipefail
```

The second command shows the catch. With pipefail on, a producer killed by SIGPIPE counts as a failure, even though cutting it off early was exactly what you wanted. Scripts that use `set -o pipefail` (and many start with `set -euo pipefail`) must be careful with `| head` and `| grep -q`, which also stops reading at the first match.

> [!TIP]
> `cmd1 |& cmd2` is bash shorthand for `cmd1 2>&1 | cmd2`: it sends standard error through the pipe as well, for example `make |& tee build.log`.

::exercise[fail-loudly]

## What you learned

- `|` connects stdout to stdin through a kernel buffer; every stage is its own process, and all stages run at the same time.
- Filters such as `cut`, `sort`, `uniq -c`, `sort -rn` and `head` are built into pipelines one stage at a time; `uniq` needs sorted input.
- `tee` saves a copy of the stream mid-pipeline, and `sudo tee` writes files your shell can't open.
- When a reader exits, the writer gets SIGPIPE, which is why `head` can end an endless pipeline.
- A pipeline's status is its last command's; `PIPESTATUS` shows every stage, and `set -o pipefail` reports failures from any stage.
