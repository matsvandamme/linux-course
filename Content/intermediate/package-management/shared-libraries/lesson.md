# Shared libraries

Most programs don't contain all their own code. Functions that many programs need, from printing text to compressing data, live in **shared libraries**, and one copy on disk serves every program that uses it. That saves space, and a security fix in a library reaches every program at once. It also means a program can fail to start because it can't find a library. In this lesson you'll build a library, watch a program fail to find it, and fix that in the two standard ways.

## Static and dynamic linking

When a C program is compiled, the **linker** joins your code to the library functions it calls. It can do that in two ways:

- **Static linking** copies the library code into the program file. The program is self-contained, but larger, and it keeps an old copy of the library until you rebuild it.
- **Dynamic linking** only records the library's **name** in the program. Each time the program starts, the **dynamic linker**, `ld.so`, finds that library and loads it into memory alongside the program.

Almost everything on Ubuntu is dynamically linked. Shared library files are named `lib<name>.so.<version>`, where *so* stands for *shared object*.

## Build a library, break a program

Your lesson folder has a small demo in `~/lessons/shared-libraries/demo`: `greet.c` defines a function `greet`, and `main.c` calls it. Compile `greet.c` into a shared library, then compile `main.c` into a program that uses it:

```console verify=output exit=127
$ cd ~/lessons/shared-libraries/demo
$ gcc -shared -fPIC -Wl,-soname,libgreet.so.1 -o libgreet.so.1 greet.c
$ ln -sf libgreet.so.1 libgreet.so
$ gcc -o hello main.c -L. -lgreet
$ ./hello
./hello: error while loading shared libraries: libgreet.so.1: cannot open shared object file: No such file or directory
```

Here's what each step did:

- `-shared -fPIC` builds a shared library of code that works at any memory address.
- `-Wl,-soname,libgreet.so.1` passes an option to the linker that stores the library's **soname**, the name programs will ask for. The major version in it, `.1`, only changes when the library changes incompatibly.
- `ln -sf` creates `libgreet.so`, the name without a version, which is the one the linker looks for at **build** time.
- `-L.` adds the current directory to the build-time search, and `-lgreet` links against `libgreet.so`.

The build worked, but `./hello` didn't start, and exit status 127 came from the dynamic linker, not from your program. The build-time search (`-L.`) is a different search from the one that happens when a program runs, and `ld.so` doesn't look in the current directory.

## Investigating: readelf and ldd

The program records the sonames it needs in its `NEEDED` entries, and the library carries its own `SONAME`:

```console verify=output
$ cd ~/lessons/shared-libraries/demo
$ readelf -d hello | grep NEEDED
 0x0000000000000001 (NEEDED)             Shared library: [libgreet.so.1]
 0x0000000000000001 (NEEDED)             Shared library: [libc.so.6]
$ readelf -d libgreet.so.1 | grep SONAME
 0x000000000000000e (SONAME)             Library soname: [libgreet.so.1]
$ ldd ./hello | grep greet
	libgreet.so.1 => not found
```

`ldd` asks the dynamic linker to resolve every library a program needs, including the libraries those libraries need, and prints where each one would come from, or `not found`. Try it on a system program:

```bash
ldd /usr/bin/ls
```

Each line shows a soname, an arrow and the file it resolves to, followed by the address where it was loaded, which changes on every run. The directory names contain your processor's architecture, such as `/lib/x86_64-linux-gnu` or `/lib/aarch64-linux-gnu`.

> [!WARNING]
> `ldd` may run the program to do its work, so don't use it on programs you don't trust. `readelf -d` only reads the file.

## Where ld.so looks

For each soname without a slash, `ld.so` searches in this order, and stops at the first match:

1. the directories in the `LD_LIBRARY_PATH` environment variable;
2. the cache file `/etc/ld.so.cache`, a prebuilt index of the libraries in the configured directories;
3. the default directories, `/lib` and `/usr/lib`.

(A program can also carry its own search path, called `RPATH` or `RUNPATH`, which some vendors use for libraries they ship with the program.)

### For one command: LD_LIBRARY_PATH

Set `LD_LIBRARY_PATH` to a colon-separated list of directories, just for the command that needs it:

```console verify=output
$ cd ~/lessons/shared-libraries/demo
$ LD_LIBRARY_PATH=$PWD ./hello
Hello, learner! Greetings from libgreet.
```

Writing the variable before the command sets it for that one command only. That's the right scope: it's ideal for testing a library you've just built, or a program unpacked in your home directory. Exporting it in your shell startup files for good is a common mistake, because then every program you start searches those directories first, which is slow at best and loads the wrong library at worst. For security reasons, `ld.so` also ignores `LD_LIBRARY_PATH` for set-user-ID programs such as `sudo` and `passwd`.

::exercise[ld-library-path]

### For everyone: ld.so.conf.d and ldconfig

To make a library directory available to the whole system, add it to the configuration of `ldconfig`, the tool that builds `/etc/ld.so.cache`:

```console verify=output
$ cat /etc/ld.so.conf
include /etc/ld.so.conf.d/*.conf
$ cat /etc/ld.so.conf.d/libc.conf
# libc default configuration
/usr/local/lib
```

`/etc/ld.so.conf` only includes the `.conf` files in `/etc/ld.so.conf.d/`, which list one directory per line. Ubuntu already lists `/usr/local/lib`, where libraries you build from source belong. But the configuration is only read when `ldconfig` runs, so a library copied there isn't found until you run it:

```console verify=output exit=127
$ sudo cp ~/lessons/shared-libraries/demo/libgreet.so.1 /usr/local/lib/
$ ~/lessons/shared-libraries/demo/hello
/home/learner/lessons/shared-libraries/demo/hello: error while loading shared libraries: libgreet.so.1: cannot open shared object file: No such file or directory
```

```console verify=output
$ sudo ldconfig
$ ~/lessons/shared-libraries/demo/hello
Hello, learner! Greetings from libgreet.
```

When `ldconfig` runs, it scans every configured directory, reads each library's soname, creates a **symbolic link named after the soname** if one is missing, such as `libgreet.so.1 -> libgreet.so.1.2`, and writes the cache. Useful variants:

- `ldconfig -p` prints the cache, so `ldconfig -p | grep greet` shows whether a library is known;
- `sudo ldconfig -v` reports each directory and the links it creates.

Package installs run `ldconfig` for you through a `dpkg` trigger. When you add libraries by hand, it's your job.

> [!TIP]
> Third-party software often installs its own libraries in a directory such as `/opt/<vendor>/lib`. Give it its own file, `/etc/ld.so.conf.d/<vendor>.conf`, so that you can see where the directory came from and remove it in one step.

::exercise[register-library]

## What you learned

- A dynamically linked program records the sonames it needs, and `ld.so` finds and loads them every time it starts.
- `cannot open shared object file` means `ld.so` found no library with that soname; `ldd` shows which ones are `not found`, and `readelf -d` shows `NEEDED` and `SONAME`.
- `ld.so` searches `LD_LIBRARY_PATH`, then `/etc/ld.so.cache`, then `/lib` and `/usr/lib`.
- `LD_LIBRARY_PATH=dir command` fixes one command; a `.conf` file in `/etc/ld.so.conf.d/` plus `sudo ldconfig` fixes it for the whole system.
