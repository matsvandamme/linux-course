# Analysing logs

A busy web server writes a line for every request it answers, and those lines hold the answers to questions like "which pages are popular?", "who's hammering us?" and "since when are we returning errors?". You don't need a big log platform to answer them: `grep`, `awk`, `sort` and `uniq` go a very long way. In this lesson you'll analyse a real nginx access log from the course's second machine, `peer`.

## Where the log comes from

The peer runs nginx, which records every request in `/var/log/nginx/access.log` **on the peer**. When this lesson was set up, your machine and the peer itself sent the peer a hundred or so real HTTP requests: ordinary visits, a monitoring check, a few mistakes and a scanner probing for weak spots. Then setup logged in to the peer over SSH and copied the new lines to `~/lessons/analysis/access.log`.

You can fetch the peer's log yourself. On the peer, the file belongs to `www-data:adm` with mode 640, so you need `sudo` there. The `learner` account on the peer has the password `learner`:

```bash
ssh learner@peer sudo cat /var/log/nginx/access.log > ~/lessons/analysis/peer-full.log
```

The first time, `ssh` asks you to confirm the peer's host key (type `yes`), then asks for the password. `sudo` runs on the peer, but the `>` redirection is done by **your** shell, so the copy lands on your machine. That full copy also contains everything else anyone has sent the peer. The exercises use `access.log`.

## The combined log format

nginx writes access logs in a format called `combined` unless told otherwise. Its definition, from the nginx documentation, is:

```text
log_format combined '$remote_addr - $remote_user [$time_local] '
                    '"$request" $status $body_bytes_sent '
                    '"$http_referer" "$http_user_agent"';
```

Here's a real line from the peer, split into fields by `awk`. By default, awk splits a line at runs of spaces, and `$1`, `$2`, … are the pieces:

```console verify=output
$ line='172.17.0.11 - - [18/Dec/2026:03:33:49 +0000] "GET /secret HTTP/1.1" 403 162 "-" "curl/8.5.0"'
$ echo "$line" | awk '{ print $1; print $4; print $7; print $9; print $10 }'
172.17.0.11
[18/Dec/2026:03:33:49
/secret
403
162
```

| Field | Contains | Example |
|---|---|---|
| `$1` | Client IP address (`$remote_addr`) | `172.17.0.11` |
| `$2` | A literal `-` (the historical "ident" field) | `-` |
| `$3` | User name from HTTP authentication, or `-` | `-` |
| `$4`, `$5` | Local time, split at the space: `[18/Dec/2026:03:33:49` and `+0000]` | |
| `$6` | Method, with the opening quote | `"GET` |
| `$7` | The requested path, including any `?query` | `/secret` |
| `$8` | Protocol, with the closing quote | `HTTP/1.1"` |
| `$9` | Status code | `403` |
| `$10` | Bytes of response body sent | `162` |
| `$11`… | Referer and user agent, in quotes, which may contain spaces | |

Counting fields only works up to `$10`, because the user agent contains spaces. For the quoted parts, split at the double quotes instead, with `-F'"'`: then `$2` is the request line, `$4` the referer and `$6` the user agent.

```console verify=output
$ line='172.17.0.11 - - [18/Dec/2026:03:33:49 +0000] "GET /secret HTTP/1.1" 403 162 "-" "curl/8.5.0"'
$ echo "$line" | awk -F'"' '{ print $2; print $6 }'
GET /secret HTTP/1.1
curl/8.5.0
```

> [!WARNING]
> The client chooses its own user agent and referer, so anyone can claim to be Firefox or Googlebot. And behind a reverse proxy or load balancer, `$remote_addr` is the proxy's address, not the visitor's.

## Counting things: sort | uniq -c | sort -rn

Almost every log question is "how many of each?", and one pipeline answers it:

1. extract the field you care about with `awk`;
2. `sort` the values, so identical ones are next to each other;
3. `uniq -c` collapses each run of identical lines into one, with a count in front;
4. `sort -rn` sorts by that count, numerically (`-n`) and biggest first (`-r`).

How many requests used each HTTP method?

```console verify=output
$ cd ~/lessons/analysis
$ awk '{ print $6 }' access.log | sort | uniq -c | sort -rn
    107 "GET
      3 "HEAD
      2 "POST
$ awk '{ print $9 }' access.log | sort -u
200
301
403
404
405
```

`sort -u` keeps one copy of each value without counting, which is a quick way to see which status codes occur at all. Swap the field to answer other questions, and add `head` to keep the top of the list:

```bash
awk '{ print $9 }' access.log | sort | uniq -c | sort -rn
awk '{ print $1 }' access.log | sort | uniq -c | sort -rn
awk '{ print $7 }' access.log | sort | uniq -c | sort -rn | head -5
awk -F'"' '{ print $6 }' access.log | sort | uniq -c | sort -rn
```

These count requests per status code, per client address, per path and per user agent. You'll see three client addresses: your machine's, `127.0.0.1` and the peer's own network address, because some requests came from the peer itself.

::exercise[top-paths]

## Filtering first, then counting

To answer a narrower question, filter before you count. awk can test a field:

| Filter | Keeps |
|---|---|
| `awk '$9 == 404'` | Requests answered with *Not Found* |
| `awk '$9 ~ /^4/'` | Every 4xx: client errors, such as a missing page or forbidden access |
| `awk '$9 >= 500'` | 5xx: server errors, the ones that page you at night |
| `awk '$1 == "127.0.0.1"'` | Requests from one client |
| `grep ' "POST '` | POST requests (`grep` works too when the pattern is unambiguous) |

Combine a filter with the counting pipeline. For example, which paths were not found, and how often?

```bash
awk '$9 == 404 { print $7 }' access.log | sort | uniq -c | sort -rn
```

Many questions are about time: when did the errors start, and how busy was each minute? The timestamp is in `$4`, as `[18/Dec/2026:03:33:49`. Characters 2 to 18 are the date, hour and minute, so `substr($4, 2, 17)` groups by minute. The log is already in time order, so `uniq -c` needs no `sort`:

```bash
awk '{ print substr($4, 2, 17) }' access.log | uniq -c
awk '$9 ~ /^4/ { print substr($4, 2, 17) }' access.log | uniq -c
```

Setup sent all its requests within a second or two, so you'll see just one or two minutes here. On a real server, the same command shows the traffic over the day.

awk can also do the counting itself, with an array indexed by the value. This sums the bytes sent to each client:

```bash
awk '{ bytes[$1] += $10 } END { for (ip in bytes) print bytes[ip], ip }' access.log | sort -rn
```

::exercise[noisy-client]

## On a real server

- Rotated logs are compressed (`access.log.2.gz`). `zcat -f access.log*` reads plain and compressed files alike, and `zgrep` searches them.
- `tail -f access.log | grep --line-buffered ' 50[0-9] '` watches for server errors live.
- `$7` includes query strings, so `/search?q=a` and `/search?q=b` count separately. `split($7, p, "?")` and then `p[1]` gives you just the path.

## What you learned

- nginx's `combined` format has the client in `$1`, the time in `$4`, the path in `$7`, the status in `$9` and the bytes in `$10`. Split with `-F'"'` for the referer and user agent.
- `awk '{ print $N }' | sort | uniq -c | sort -rn | head` counts anything and shows the top entries.
- Filter first (`$9 ~ /^4/`, `$9 >= 500`), then count. `substr($4, 2, 17)` groups requests by minute.
- Logs can live on another machine: `ssh host sudo cat file > copy` fetches them, and the user agent and referer are claims by the client, not facts.
