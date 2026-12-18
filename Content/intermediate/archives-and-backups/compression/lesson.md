# Compression tools

tar bundles files but doesn't make them any smaller. For that you need a compressor. Linux has several, and each one strikes a different balance between how small the result gets, how long it takes, and how much memory it needs. In this lesson you'll measure those trade-offs yourself instead of taking anyone's word for them.

## One stream in, one stream out

A compressor works on **one** stream of bytes. It doesn't know about folders, owners or permissions, which is exactly why it's paired with tar. These four are installed here:

| Tool | Suffix | Method | Decompress with |
|---|---|---|---|
| `gzip` | `.gz` | Lempel-Ziv (LZ77), the same family as zip | `gzip -d`, `gunzip`, `zcat` |
| `bzip2` | `.bz2` | Burrows-Wheeler block sorting | `bzip2 -d`, `bunzip2`, `bzcat` |
| `xz` | `.xz` | LZMA2 | `xz -d`, `unxz`, `xzcat` |
| `zstd` | `.zst` | Zstandard | `zstd -d`, `unzstd`, `zstdcat` |

They share most of their options: `-d` decompresses, `-k` keeps the input file, `-c` writes to standard output, `-t` tests a compressed file, `-v` reports what happened, and a number like `-1` or `-9` picks the level. There is one surprise, though:

```console verify=output
$ cd ~/lessons/compression/demo
$ rm -f numbers.txt*
$ seq 1 2000 > numbers.txt
$ gzip numbers.txt
$ ls -1 numbers*
numbers.txt.gz
$ gzip -d numbers.txt.gz
$ gzip -k numbers.txt
$ zstd -q numbers.txt
$ ls -1 numbers*
numbers.txt
numbers.txt.gz
numbers.txt.zst
```

`gzip`, `bzip2` and `xz` **replace** the original with the compressed file, unless you add `-k`. `zstd` keeps the original by default, and needs `--rm` to delete it. (`-q` only silenced zstd's one-line report.)

Testing and reading compressed files works without unpacking them to disk:

```console verify=output exit=1
$ cd ~/lessons/compression/demo
$ gzip -t numbers.txt.gz && echo intact
intact
$ zstdcat numbers.txt.zst | tail -n 1
2000
$ head -c 100 numbers.txt.gz > broken.gz
$ gzip -t broken.gz
gzip: broken.gz: unexpected end of file
```

That last command exits with status 1. `-t` decompresses everything and checks the stored checksum, so it notices damage before you depend on the file.

::exercise[keep-original]

## Measuring the trade-offs

Levels trade time for size: `-1` is fastest, and higher numbers try harder. The defaults are `-6` for gzip and xz, `-9` for bzip2 and `3` for zstd, whose levels go up to 19 (22 with `--ultra`). The only honest way to compare is with real data, so archive Vim's 40 MB of runtime files, which are plain text, and time each tool. The `time` keyword reports how long a command took:

```bash
cd ~/lessons/compression/demo
tar -cf vim.tar -C /usr/share vim
time zstd -q -1 -c vim.tar > vim.tar.1.zst
time gzip -1 -c vim.tar > vim.tar.1.gz
time zstd -q -c vim.tar > vim.tar.zst
time gzip -c vim.tar > vim.tar.gz
time bzip2 -c vim.tar > vim.tar.bz2
time xz -1 -c vim.tar > vim.tar.1.xz
time zstd -q -19 -c vim.tar > vim.tar.19.zst
time xz -c vim.tar > vim.tar.xz
ls -l vim.tar*
```

To time decompression, try for example `time zstd -dc vim.tar.zst > /dev/null`. Remove the files afterwards with `rm vim.tar*`, because together they take about 120 MB. One run in this container gave these results for the 39.4 MB archive. Your times will differ with your Mac, but the pattern holds:

| Command | Result | Ratio | Compress | Decompress |
|---|---|---|---|---|
| `zstd -1` | 13.3 MB | 34% | 0.06 s | 0.03 s |
| `gzip -1` | 14.0 MB | 35% | 0.3 s | 0.15 s |
| `zstd` (level 3) | 10.4 MB | 26% | 0.08 s | 0.03 s |
| `gzip` (level 6) | 12.1 MB | 31% | 0.8 s | 0.14 s |
| `bzip2` | 9.6 MB | 24% | 1.6 s | 0.5 s |
| `xz -1` | 9.1 MB | 23% | 0.9 s | 0.3 s |
| `zstd -19` | 7.5 MB | 19% | 7.5 s | 0.03 s |
| `xz` (level 6) | 6.9 MB | 18% | 7.1 s | 0.2 s |

So:

- **zstd** at its default beats gzip on both size and speed, and it decompresses very fast at every level.
- **xz** makes the smallest files but is slow to compress. It suits things compressed once and downloaded many times, such as release tarballs and packages.
- **gzip** is neither the smallest nor the fastest, but practically every system can read it.
- Text and logs shrink a lot. Already-compressed data, like JPEG photos, video or `.deb` packages, hardly shrinks at all, and compressing it again just wastes time.

### Memory

Higher levels also need more memory, both to compress and to decompress. `xz -vv` reports what a preset needs:

```console verify=output
$ cd ~/lessons/compression/demo
$ xz -vv -c numbers.txt 2>&1 >/dev/null | grep memory
xz: 94 MiB of memory is required. The limiter is disabled.
xz: Decompression will need 9 MiB of memory.
$ xz -9 -vv -c numbers.txt 2>&1 >/dev/null | grep memory
xz: 674 MiB of memory is required. The limiter is disabled.
xz: Decompression will need 65 MiB of memory.
```

(`2>&1 >/dev/null` sends xz's messages into the pipe and throws the compressed data away.) The xz man page has the full table. It matters on small machines: a file made with `xz -9` needs 65 MiB of memory just to **decompress**, on every machine that ever unpacks it. bzip2 levels select a block size from 100 kB to 900 kB and use far less memory, and zstd keeps its levels 20 to 22 behind `--ultra` because they use a lot more memory.

## Compressed tar archives

tar can run the compressor for you, so you never need the intermediate `.tar` file:

| Option | Compressor | Usual suffix |
|---|---|---|
| `-z` (`--gzip`) | gzip | `.tar.gz` or `.tgz` |
| `-j` (`--bzip2`) | bzip2 | `.tar.bz2` |
| `-J` (`--xz`) | xz | `.tar.xz` |
| `--zstd` | zstd | `.tar.zst` |
| `-a` (`--auto-compress`) | chosen from the suffix | any of the above |

`file` looks at a file's first bytes to tell you what it really is, whatever its name:

```console verify=output
$ cd ~/lessons/compression/demo
$ tar -czf project.tar.gz project
$ tar -cJf project.tar.xz project
$ tar --zstd -cf project.tar.zst project
$ tar -caf project.tar.bz2 project
$ file project.tar.gz project.tar.xz project.tar.zst project.tar.bz2
project.tar.gz:  gzip compressed data, from Unix, original size modulo 2^32 10240
project.tar.xz:  XZ compressed data, checksum CRC64
project.tar.zst: Zstandard compressed data (v0.8+), Dictionary ID: None
project.tar.bz2: bzip2 compressed data, block size = 900k
$ tar -tf project.tar.zst | sort
project/
project/README.md
project/src/
project/src/app.sh
```

When **reading** an archive file, GNU tar recognises the compression by itself, so `tar -tf` and `tar -xf` need no `-z` or `--zstd`. That only works for files, though. From a pipe, tar can't look ahead, so you must name the compressor:

```console verify=output exit=2
$ cd ~/lessons/compression/demo
$ cat project.tar.zst | tar -tf -
tar: Archive is compressed. Use --zstd option
tar: Error is not recoverable: exiting now
```

Here `-f -` means "the archive is standard input". `cat project.tar.zst | tar --zstd -tf -` works.

::exercise[zstd-tarball]

## zip: a different model

`zip` does both jobs at once, archiving and compressing, but in a different order: it compresses **each file separately** and then collects the results, with a table of contents at the end. tar + gzip compresses the **whole archive** as one stream. Each approach has its strengths:

- **zip** can extract or replace one member without decompressing the rest, and damage to one member doesn't ruin the others. Windows and macOS open zip files without extra software, which is why zip is the format for sharing with people outside Linux.
- **tar + compressor** finds the repetition *between* files, so many small similar files shrink far better. tar also records Unix owners, permissions, links and special files as a matter of course. zip stores Unix permissions too, and Info-ZIP's `unzip` restores them, but it restores the owner and group only when you ask with `-X`.

Your demo folder has 300 small, nearly identical config files. Pack them both ways, and look inside the zip archive:

```console verify=output
$ cd ~/lessons/compression/demo
$ zip -qr small.zip small
$ tar -czf small.tar.gz small
$ unzip -Z1 small.zip | wc -l
301
$ unzip -Z1 small.zip | sort | head -n 3
small/
small/conf1.ini
small/conf10.ini
```

`-r` makes zip recurse into folders and `-q` keeps it quiet. The zip archive holds 301 members, the folder and its 300 files. Now compare the sizes:

```bash
ls -l small.zip small.tar.gz
```

In the course container, `small.zip` came out at about 63 KB and `small.tar.gz` at under 5 KB, from under 15 KB of text. zip had to start from scratch for every file, and its per-file headers alone outweigh gzip's whole result.

`unzip -l` lists the members with sizes and dates, and `-Z1` (zipinfo mode, names only) is handy in scripts. Extract with `unzip file.zip`, or `unzip file.zip -d folder` to unpack somewhere else.

::exercise[unpack-delivery]

## What you learned

- tar archives and a compressor shrinks one stream. gzip, bzip2 and xz replace their input unless you use `-k`, while zstd keeps it unless you use `--rm`.
- `-t` tests a compressed file, `-c` writes to standard output, and the `*cat` tools read compressed files directly.
- zstd is fast at every level, xz is smallest but slow, gzip is universal, and higher levels cost memory for everyone who decompresses.
- `tar -z`, `-j`, `-J`, `--zstd` or `-a` compress archives. Reading a file needs no option, but reading from a pipe does.
- zip compresses each file separately, which allows random access and portability. tar + compressor shrinks many similar files much better.
