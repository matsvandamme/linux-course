# Reverse proxy

Real web applications rarely face the internet directly. An application server, written in Python, Java, Node or PHP, listens on a local port, and nginx sits in front of it as a **reverse proxy**: it accepts the client's connection, opens a second connection to the application (the **backend** or **upstream**), passes the request on and relays the answer back. In this lesson you put nginx in front of a small backend and learn what changes on the way through.

## Why put a proxy in front?

From the client's point of view, nginx *is* the website. That one position lets it:

- serve several applications under one address and port, routed by host name or path;
- terminate TLS, so the backends can speak plain HTTP (next lessons);
- serve static files itself, buffer slow clients, add headers, log every request in one format;
- spread load over several backend servers and survive one of them failing.

The price is that the backend no longer talks to the client: it sees a connection *from nginx*. Keep that in mind; it explains most of this lesson.

## Meet the backend

Your lesson folder contains `backend.py`, a tiny Python web server, and it's already running on `127.0.0.1:9280`. It answers every request by describing the request it received:

```console verify=output
$ curl -s http://127.0.0.1:9280/hello
backend on port 9280 received:
  path: /hello
  Host: 127.0.0.1:9280
  X-Forwarded-For: (none)
```

It only listens on `127.0.0.1`, so nothing outside this machine can reach it directly. That's the usual arrangement behind a proxy.

> [!NOTE]
> If the backend isn't running (for example after the environment restarted), start it again with `setsid python3 ~/lessons/reverse-proxy/backend.py 9280 >/dev/null 2>&1 &`. `setsid` detaches it from your terminal, so it keeps running when you close the shell.

## proxy_pass

A single directive turns a `location` into a proxy:

```text
location / {
    proxy_pass http://127.0.0.1:9280;
}
```

Your lesson folder also has `demo.conf`, a proxy on port 8281 with several such locations. Read it with `cat ~/lessons/reverse-proxy/demo.conf`, then install it as an extra file in `/etc/nginx/conf.d`, test, and start nginx (if nginx is already running, run `sudo nginx -s reload` instead of `sudo nginx`):

```console verify=output
$ sudo cp ~/lessons/reverse-proxy/demo.conf /etc/nginx/conf.d/ns-proxy-demo.conf
$ sudo nginx -t
nginx: the configuration file /etc/nginx/nginx.conf syntax is ok
nginx: configuration file /etc/nginx/nginx.conf test is successful
$ sudo nginx
$ curl -s http://127.0.0.1:8281/plain/hello
backend on port 9280 received:
  path: /plain/hello
  Host: 127.0.0.1:9280
  X-Forwarded-For: (none)
```

The request went to nginx on port 8281, and nginx asked the backend for the same path.

::exercise[proxy-to-backend]

## Headers: what the backend sees

Look at the last answer again. The backend received `Host: 127.0.0.1:9280`, not the host name the client asked for, and it has no idea who the client was. That's nginx's default behaviour: it sends `Host: $proxy_host`, the host and port written in `proxy_pass`, plus `Connection: close`, and doesn't pass the client's own `Host` header along.

It matters most with an **upstream** group, a named list of backend servers that nginx spreads requests over (round-robin by default):

```text
upstream ns_demo {
    server 127.0.0.1:9280;
}
```

```console verify=output
$ curl -s http://127.0.0.1:8281/grouped/x
backend on port 9280 received:
  path: /grouped/x
  Host: ns_demo
  X-Forwarded-For: (none)
```

Now `$proxy_host` is the group's name, which means nothing to an application that builds links or picks a site from `Host`. The fix is `proxy_set_header`, which sets a header on the request to the backend:

```text
location / {
    proxy_pass http://ns_demo;
    proxy_set_header Host $host;
    proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
}
```

- `$host` is the host name from the client's request (without the port).
- `X-Forwarded-For` is the conventional header listing the client addresses a request passed through. `$proxy_add_x_forwarded_for` takes the client's own `X-Forwarded-For`, if any, and appends `$remote_addr`, the address nginx saw.

Many configurations also set `X-Real-IP $remote_addr` and `X-Forwarded-Proto $scheme`. Ubuntu ships such a set in `/etc/nginx/proxy_params` (it uses `$http_host`, the client's `Host` header including any port), which you can `include proxy_params;` instead of typing the lines.

> [!WARNING]
> X-Forwarded-For is just text a client can send too. A backend should only trust it when the connection comes from its own proxy, and then only the address the proxy added.

::exercise[forward-headers]

## The trailing slash rule

Whether `proxy_pass` contains a **URI**, a path after the host and port, changes what the backend receives:

- **Without a URI** (`proxy_pass http://127.0.0.1:9280;`) the request URI is passed on as the client sent it.
- **With a URI**, even just `/` (`proxy_pass http://127.0.0.1:9280/;`), the part of the URI that matched the `location` is **replaced** by that URI.

The demo has both:

```console verify=output
$ curl -s http://127.0.0.1:8281/plain/hello | grep path
  path: /plain/hello
$ curl -s http://127.0.0.1:8281/stripped/hello | grep path
  path: /hello
```

`location /stripped/` with `proxy_pass http://127.0.0.1:9280/;` swapped `/stripped/` for `/`. This is how you mount an application that thinks it lives at `/` under a prefix like `/api/`. Keep the slashes in step: `location /api` (no slash) with `proxy_pass …/;` turns `/api/items` into `//items`.

::exercise[strip-prefix]

## When the backend fails: 502 and 504

When the proxy can't get a good answer, nginx answers with an error of its own, and the code tells you which side to look at:

| Code | Meaning | Typical cause |
|---|---|---|
| 502 Bad Gateway | the proxy got no valid response from the backend | backend not running, wrong port, backend crashed mid-answer |
| 504 Gateway Timeout | the backend didn't answer in time | backend too slow for `proxy_read_timeout` (60 s by default) |

The demo sends `/down/` to port 9299, where nothing listens:

```console verify=output
$ curl -s -o /dev/null -w '%{http_code}\n' http://127.0.0.1:8281/down/
502
$ sudo tail -n 1 /var/log/nginx/error.log | grep -o 'connect() failed ([^)]*)'
connect() failed (111: Connection refused)
```

The backend takes three seconds over `/slow`, but the demo's `/slow` location sets `proxy_read_timeout 1s;`:

```console verify=output
$ curl -s -o /dev/null -w '%{http_code}\n' http://127.0.0.1:8281/slow
504
$ sudo tail -n 1 /var/log/nginx/error.log | grep -o 'upstream timed out ([^)]*)'
upstream timed out (110: Connection timed out)
```

`proxy_read_timeout` limits the wait *between two reads* from the backend, not the whole response. Its sibling `proxy_connect_timeout` limits how long nginx waits to set up the connection.

> [!TIP]
> On a 502 or 504, the browser shows only nginx's error page. The full story, with the upstream address nginx tried, is always in `/var/log/nginx/error.log`. Then test the backend directly with `curl`, bypassing nginx, to find out which side is broken.

## What you learned

- A reverse proxy accepts the client's connection and makes its own to a backend; `proxy_pass` turns a `location` into one, and `upstream` names a group of backends.
- By default the backend sees `Host: $proxy_host` and nothing about the client; `proxy_set_header Host $host` and `X-Forwarded-For $proxy_add_x_forwarded_for` pass that information on.
- `proxy_pass` without a URI passes the request URI unchanged; with a URI (even `/`) it replaces the matched location prefix.
- 502 means no valid answer from the backend, 504 means no answer in time; the error log says which upstream failed and why.
