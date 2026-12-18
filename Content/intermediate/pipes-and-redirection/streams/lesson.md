# Standard streams

Every program you run starts life with three open channels: one to read from, one to write results to, and one to complain on. The shell decides where those channels lead before the program even starts. Once you see how that works, redirection stops being a list of symbols to memorise and becomes one simple idea.

## Three numbered streams

When a process opens a file, the kernel doesn't hand back the file itself. It hands back a small number, a **file descriptor**, and the process uses that number for every later read or write. The kernel always picks the lowest number that isn't in use yet.

By convention, three numbers are already taken when a program starts, because its parent (usually your shell) left them open:

| Number | Name | Used for |
|---|---|---|
| 0 | standard input, **stdin** | the data the program reads |
| 1 | standard output, **stdout** | the program's normal results |
| 2 | standard error, **stderr** | error messages and diagnostics |

So the first file a program opens itself gets number 3. In your terminal, all three point at the terminal device. Every process can see its own descriptors under `/proc/self/fd`:

```bash
ls -l /proc/self/fd
```

You'll see `0`, `1` and `2` pointing at something like `/dev/pts/0`, your terminal, plus a `3` that `ls` opened to read the directory itself.

**Redirection** means asking the shell to point one of those numbers somewhere else before the command runs. `readlink` prints what a link points at, so it can show you where its own descriptor leads:

```console verify=output
$ cd ~/lessons/streams
$ readlink /proc/self/fd/0 < /etc/hostname
/etc/hostname
$ readlink /proc/self/fd/1 > where.txt
$ cat where.txt
/home/learner/lessons/streams/where.txt
```

The program didn't open those files. The shell did, and the program simply inherited descriptors 0 and 1 already pointing there.

## Sending output to a file: > and >>

Your lesson folder contains a tiny script, `both.sh`, that writes to both output streams:

```console verify=output
$ cd ~/lessons/streams
$ cat both.sh
#!/bin/bash
echo "out: line one"
echo "err: something failed" >&2
echo "out: line two"
$ ./both.sh
out: line one
err: something failed
out: line two
```

On screen the two streams look the same, but they are separate channels. (`>&2` inside the script sends that one `echo` to descriptor 2; you'll see why it's written that way in a moment.) `>` redirects descriptor 1, so only the normal output goes into the file:

```console verify=output
$ cd ~/lessons/streams
$ ./both.sh > out-demo.txt
err: something failed
$ cat out-demo.txt
out: line one
out: line two
```

The error still reached your screen. That's the whole point of stderr: when you save or pipe a program's results, its complaints stay visible instead of disappearing into the data.

The two output operators differ in how they open the file:

- `>` creates the file, or **truncates** it to zero bytes if it already exists;
- `>>` creates the file, or **appends** to the end if it already exists.

```console verify=output
$ cd ~/lessons/streams
$ echo "first" > append-demo.txt
$ echo "second" >> append-demo.txt
$ cat append-demo.txt
first
second
```

The shell opens, and truncates, the file *before* the command starts. That leads to a classic mistake: `sort nums.txt > nums.txt` doesn't sort the file in place.

```console verify=output
$ cd ~/lessons/streams
$ printf '3\n1\n2\n' > nums.txt
$ sort nums.txt > nums.txt
$ wc -c nums.txt
0 nums.txt
```

By the time `sort` opened `nums.txt` to read it, the shell had already emptied it, so `sort` read nothing and wrote nothing.

> [!WARNING]
> Never redirect a command's output into a file that the same command reads. Write to a new file and rename it afterwards, or use the command's own option for this, such as `sort -o nums.txt nums.txt`.

### A safety net: noclobber

Because one mistyped `>` can wipe a file, bash has an option that refuses to overwrite existing files. `set -o noclobber` switches it on, `>|` overrides it for a single command, and `set +o noclobber` switches it off again:

```console verify=output
$ cd ~/lessons/streams
$ echo "first" > clobber-demo.txt
$ set -o noclobber
$ echo "second" > clobber-demo.txt; echo "exit: $?"
bash: clobber-demo.txt: cannot overwrite existing file
exit: 1
$ echo "third" >| clobber-demo.txt
$ cat clobber-demo.txt
third
$ set +o noclobber
```

`>>` still works with noclobber on, because appending doesn't destroy anything. Some people put `set -o noclobber` in their `~/.bashrc`; it only affects interactive typing in that shell, not scripts.

## Redirecting errors: 2>

Put a descriptor number directly in front of the operator to redirect that descriptor. `>` is really `1>`, `<` is really `0<`, and `2>` redirects standard error:

```console verify=output
$ cd ~/lessons/streams
$ ./both.sh 2> err-demo.txt
out: line one
out: line two
$ cat err-demo.txt
err: something failed
```

There must be no space between the `2` and the `>`. `./both.sh 2 > file` would pass `2` to the script as an argument and redirect stdout.

::exercise[errors-only]

## Throwing output away: /dev/null

`/dev/null` is a special file that accepts everything written to it and discards it; reading from it gives end-of-file straight away. Redirect a stream there when you don't want to see it:

```console verify=output
$ ls /etc/hostname /nope 2> /dev/null; echo "exit: $?"
/etc/hostname
exit: 2
```

The error message is gone, but the **exit status** still says something failed. Hiding a message doesn't fix the problem, so be careful when you silence errors in scripts.

## Both streams into one file: 2>&1 and &>

`2>&1` means "make descriptor 2 a **copy** of descriptor 1": from now on, 2 points wherever 1 points *at this moment*. Redirections are processed from left to right, so their order matters:

```console verify=output
$ cd ~/lessons/streams
$ ./both.sh > right-order.txt 2>&1
$ cat right-order.txt
out: line one
err: something failed
out: line two
$ ./both.sh 2>&1 > wrong-order.txt
err: something failed
$ cat wrong-order.txt
out: line one
out: line two
```

Read them left to right, the way the shell does:

- `> right-order.txt 2>&1`: first 1 goes to the file, then 2 becomes a copy of 1, which is the file. Both streams land in the file.
- `2>&1 > wrong-order.txt`: first 2 becomes a copy of 1, which is still the terminal; then 1 alone moves to the file. The error stays on screen.

bash also has a shorthand, `&> file`, which means exactly `> file 2>&1`, and `&>> file`, which means `>> file 2>&1`. That's also why the script used `>&2`: it's `1>&2`, "make stdout a copy of stderr" for that one `echo`.

Why not just `> file 2> file`? That opens the file **twice**, and each opening keeps its own write position. The two streams then overwrite each other's bytes:

```console verify=output
$ cd ~/lessons/streams
$ ./both.sh > twice.txt 2> twice.txt
$ cat twice.txt
err: somethingout: line two
```

Both streams started writing at byte 0: the error message overwrote `out: line one`, then stdout carried on from its own position, 14 bytes in. `2>&1` doesn't open anything: both descriptors share one open file and one position, so every write lands after the previous one.

::exercise[one-log]

## Reading from a file: <

`<` connects a file to standard input. Many commands accept a file name as an argument too, but there's a visible difference:

```console verify=output
$ wc -l /etc/hostname
1 /etc/hostname
$ wc -l < /etc/hostname
1
```

With an argument, `wc` opened the file itself and knows its name. With `<`, the shell opened it, and `wc` just reads descriptor 0 without knowing where the data comes from. That anonymity is exactly what lets you swap a file for another program's output, which is the subject of the next lesson.

## What you learned

- Every process starts with file descriptors 0 (stdin), 1 (stdout) and 2 (stderr), and the kernel numbers new files from the lowest free slot.
- `>` truncates, `>>` appends, `2>` redirects errors, and `<` feeds a file to stdin. The shell opens these files before the command runs.
- `set -o noclobber` stops `>` from overwriting files, and `>|` overrides it.
- `2>&1` copies descriptor 1 as it is at that point, so `> file 2>&1` captures both streams and `2>&1 > file` doesn't. `&> file` is the shorthand.
- `/dev/null` discards whatever is written to it, but the exit status still reports failure.
