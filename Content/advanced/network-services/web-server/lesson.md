# Serving a website with nginx

A web server is a program that waits on a TCP port, reads HTTP requests and answers them, usually with files from disk. **nginx** (say "engine x") is one of the most widely used, both as a web server and as the reverse proxy you'll build in the next lesson. In this lesson you start it by hand, read its configuration, and publish a small site of your own.

## One master, several workers

nginx is already installed in your environment, but it isn't running: there's no systemd here, so you start daemons yourself.

```console verify=output
$ nginx -v
nginx version: nginx/1.24.0 (Ubuntu)
```

Before starting nginx, always let it check its configuration. `-t` parses every configuration file and reports problems without touching a running server:

```console verify=output
$ sudo nginx -t
nginx: the configuration file /etc/nginx/nginx.conf syntax is ok
nginx: configuration file /etc/nginx/nginx.conf test is successful
$ sudo nginx
$ ps -C nginx -o user=,args= | sort -u
root     nginx: master process nginx
www-data nginx: worker process
```

`sudo nginx` returns at once because nginx puts itself in the background. `ps` shows the two kinds of process it leaves behind (`sort -u` folds the identical worker lines into one):

- The **master process** runs as root. It reads the configuration, opens the listening ports and log files, and manages the workers. It never answers a request itself. On a normal Linux system only root may open ports below 1024, such as 80. (Docker relaxes that inside containers: `/proc/sys/net/ipv4/ip_unprivileged_port_start` is `0` here.)
- The **worker processes** run as the unprivileged user `www-data`, named by the `user` directive in `/etc/nginx/nginx.conf`, and do all the work. `worker_processes auto;` starts one per CPU core, so your list may be longer than you'd expect.

Why the split? A bug in request handling happens in a worker that can't read root's files, and the master can replace workers without closing the ports.

> [!NOTE]
> If you get `bind() to 0.0.0.0:80 failed (98: Address already in use)`, nginx is already running, perhaps from another lesson. That's fine: use `sudo nginx -s reload` instead of starting it again.

Ubuntu's default site answers on port 80:

```console verify=output
$ curl -s http://127.0.0.1/ | grep '<title>'
<title>Welcome to nginx!</title>
$ curl -s -o /dev/null -w '%{http_code}\n' http://127.0.0.1/no-such-page
404
```

`curl -s` (*silent*) hides the progress meter, `-o /dev/null` throws the page away, and `-w` writes out details such as the HTTP status code.

## How the configuration is built

`/etc/nginx/nginx.conf` is made of **directives**: simple ones end with `;`, and block directives such as `events`, `http`, `server` and `location` group others in braces. The blocks nest, and the nesting is the **context** each directive belongs to. Stripped of comments, Ubuntu's file looks like this (shortened):

```text
user www-data;
worker_processes auto;
pid /run/nginx.pid;
error_log /var/log/nginx/error.log;

events {
    worker_connections 768;
}

http {
    include /etc/nginx/mime.types;
    access_log /var/log/nginx/access.log;
    include /etc/nginx/conf.d/*.conf;
    include /etc/nginx/sites-enabled/*;
}
```

Everything about HTTP lives in the `http` block, which pulls in more files with `include`. Ubuntu's convention: you write each site in `/etc/nginx/sites-available/`, and *enable* it with a symlink in `/etc/nginx/sites-enabled/`. Removing the link disables the site without deleting it. Files ending in `.conf` in `/etc/nginx/conf.d/` are included too.

To see the whole configuration as nginx reads it, with every include expanded, run:

```bash
sudo nginx -T | less
```

## Server blocks

Each site is a `server` block. Here is the default one from `/etc/nginx/sites-enabled/default`, without comments:

```text
server {
    listen 80 default_server;
    listen [::]:80 default_server;

    root /var/www/html;
    index index.html index.htm index.nginx-debian.html;

    server_name _;

    location / {
        try_files $uri $uri/ =404;
    }
}
```

- `listen` gives the address and port. `listen 80;` means every IPv4 address; `[::]:80` adds IPv6.
- `server_name` lists the host names this block answers for. When several blocks listen on the same port, nginx compares the request's `Host` header with each `server_name`. If none matches, the port's **default server** answers: the one marked `default_server`, or otherwise the first one defined for that port. `_` is just a name that never matches anything.
- `root` is the **document root**: nginx builds the file path by appending the request's URI to it, so `/about.html` becomes `/var/www/html/about.html`.
- `index` names the files to try when the URI ends in `/`.
- A `location` block applies to URIs that start with its prefix; `/` matches everything not matched more specifically.
- `try_files` tries each argument in turn: `$uri` (a file), `$uri/` (a directory), and if neither exists, the last argument, here an error `=404`.

> [!WARNING]
> The workers read your files as `www-data`, which needs read permission on the files and execute (search) permission on **every directory on the path**. Your home directory is `drwxr-x---`, so a document root inside it gives `403 Forbidden` however open the files themselves are. Publish copies in `/var/www` instead.

A minimal site of your own looks like this:

```text
server {
    listen 8180;
    server_name localhost;

    root /var/www/ns-site;
    index index.html;

    location / {
        try_files $uri $uri/ =404;
    }
}
```

The usual workflow after any change is: edit, `sudo nginx -t`, then reload. Never skip the test.

::exercise[own-site]

## root versus alias

`root` *appends* the URI; `alias` *replaces* the part of the URI matched by the location. With

```text
location /manual/ {
    root /var/www;
}
```

a request for `/manual/guide.html` reads `/var/www/manual/guide.html`: the directory has to be called `manual`. With

```text
location /manual/ {
    alias /var/www/ns-manual/;
}
```

the same request reads `/var/www/ns-manual/guide.html`: `/manual/` was swapped for `/var/www/ns-manual/`. Use `alias` when the URL and the directory name differ, and keep the trailing slashes of the location and the alias in step. When they end in the same name, nginx's documentation recommends plain `root`.

::exercise[manual-alias]

## Logs

nginx keeps two kinds of log, both in `/var/log/nginx/` and readable by root and the `adm` group only, hence `sudo`:

- the **access log** has one line per request, in the *combined* format: client address, time, request line, status, size, referrer and user agent;
- the **error log** has problems and notices: files that can't be opened, backends that don't answer, configuration warnings.

Watch your own request arrive. `awk` picks out the client, the path and the status, because the time changes on every run:

```console verify=output
$ curl -s -o /dev/null http://127.0.0.1/no-such-page
$ sudo tail -n 1 /var/log/nginx/access.log | awk '{ print $1, $7, $9 }'
127.0.0.1 /no-such-page 404
```

`access_log` and `error_log` can be set per `server` (and even per `location`), so each site can have its own files. An `access_log` in a server block *replaces* the one inherited from `http`. When something doesn't work, look at the error log first:

```bash
sudo tail -n 20 /var/log/nginx/error.log
```

::exercise[site-log]

## Reload, restart and signals

You control a running nginx with **signals** to its master process, whose PID is in `/run/nginx.pid`. `nginx -s` sends them for you:

| Command | Signal | Effect |
|---|---|---|
| `sudo nginx -s reload` | HUP | re-read the configuration, start new workers, let old ones finish gracefully |
| `sudo nginx -s quit` | QUIT | graceful shutdown: finish current requests, then exit |
| `sudo nginx -s stop` | TERM | fast shutdown |
| `sudo nginx -s reopen` | USR1 | reopen log files (used after log rotation) |

On a **reload** the master checks the new configuration and tries to open its files and ports. If that fails, it keeps running with the old configuration and logs the error, so a reload can't take your site down. If it succeeds, new workers start and the old ones stop accepting connections, finish what they're doing and exit. The master itself carries on, as you can see:

```console verify=output
$ before=$(cat /run/nginx.pid)
$ sudo kill -HUP "$before"
$ sleep 1
$ [ "$(cat /run/nginx.pid)" = "$before" ] && echo "same master process"
same master process
```

A **restart** is a stop followed by a start: every connection is cut and the ports are closed for a moment. Without systemd, that's `sudo nginx -s quit` and then `sudo nginx` once the processes are gone. You need a restart only for the few changes a reload can't apply; for everything else, reload.

> [!TIP]
> `nginx -t` without `sudo` fails with `open() "/run/nginx.pid" failed (13: Permission denied)` even when the syntax is fine. Testing needs the same rights as running.

## What you learned

- nginx runs a root **master** that reads the configuration and opens ports, and unprivileged **workers** (`www-data`) that answer requests.
- The configuration nests `http`, `server` and `location` blocks; Ubuntu enables sites by symlinking them from `sites-available` into `sites-enabled`.
- `listen` and `server_name` choose the server block, `root` appends the URI, `alias` replaces the location's prefix, and `try_files` and `index` decide which file answers.
- Each request goes to the access log and each problem to the error log in `/var/log/nginx`.
- Always run `sudo nginx -t` before `sudo nginx -s reload` (HUP); a reload keeps the master and swaps the workers, a restart doesn't.
