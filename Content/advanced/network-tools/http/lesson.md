# HTTP from the command line

Web browsers hide HTTP behind a pretty page. On a server there's no browser, and when an API misbehaves or a site redirects in a loop you want to see the raw conversation. `curl` and `wget` show you exactly what was asked and what came back. In this lesson you talk to the nginx web server on the `peer` container next door.

## A request and a response

HTTP is a text conversation over a TCP connection. The client sends a **request**:

- a **request line**: the *method* (`GET`, `HEAD`, `POST`, …), the path and the protocol version;
- **header fields**, one `Name: value` per line, such as `Host:` (which site you want);
- an empty line, then an optional **body** (data sent with a `POST`, for example).

The server answers with a **response**: a **status line** (version, three-digit status code and a reason phrase), its own header fields, an empty line and the body, such as the HTML of a page.

`curl -v` (*verbose*) prints the conversation on stderr: lines starting with `>` are what curl sent, `<` what it received and `*` are curl's own notes. Here are just the request lines:

```console verify=output
$ curl -sv http://peer/status 2>&1 | grep '^>' | tr -d '\r'
> GET /status HTTP/1.1
> Host: peer
> User-Agent: curl/8.5.0
> Accept: */*
>
```

The `-s` (*silent*) option hides curl's progress meter and error messages, `2>&1` sends the verbose output into the pipe, and `tr -d '\r'` removes the carriage returns: HTTP/1.1 ends every header line with CR LF. The final `>` line is the empty line that ends the headers. Run `curl -v http://peer/status` on its own to see the whole exchange, including the response.

Without options, curl prints only the response body:

```console verify=output
$ curl -s http://peer/status
peer is up
```

## Looking at headers: -I and -i

Often the headers tell you more than the body. Two options show them:

- `-I` (`--head`) sends a **HEAD** request, which asks for the headers only, and prints them;
- `-i` (`--include`) does a normal request and prints the headers *before* the body.

```bash
curl -I http://peer/
curl -i http://peer/status
```

You'll see `Server:` (nginx and its version), `Date:`, `Content-Type:` (what kind of data the body is) and `Content-Length:` (its size in bytes). The date and a few other fields change on every request, which is why they aren't shown here.

The path `/old-page` has moved. Only the status line and one header field matter:

```console verify=output
$ curl -sI http://peer/old-page | grep -iE '^(HTTP|location)' | tr -d '\r'
HTTP/1.1 301 Moved Permanently
Location: http://peer/index.html
```

To save the headers in a file, redirect curl's output, or use `-D file` (`--dump-header`), which writes the headers to a file while the body goes wherever it would have gone.

::exercise[save-headers]

## Status codes

The first digit of the status code is its **class** (RFC 9110, section 15):

| Class | Meaning | Examples |
|---|---|---|
| 1xx | Informational: the request was received, carry on | 100 Continue |
| 2xx | Success | 200 OK, 201 Created, 204 No Content |
| 3xx | Redirection: go somewhere else to finish the request | 301 Moved Permanently, 302 Found, 304 Not Modified |
| 4xx | Client error: the request is wrong, or you're not allowed | 400 Bad Request, 403 Forbidden, 404 Not Found, 405 Method Not Allowed |
| 5xx | Server error: the request looked fine, but the server failed | 500 Internal Server Error, 502 Bad Gateway, 503 Service Unavailable |

When you only care about the code, as a script usually does, `-w` (`--write-out`) prints variables after the transfer, and `-o /dev/null` throws the body away:

```console verify=output
$ curl -s -o /dev/null -w '%{http_code}\n' http://peer/
200
$ curl -s -o /dev/null -w '%{http_code}\n' http://peer/no-such-page
404
```

`%{http_code}` is the status code. `-w` doesn't add a newline by itself, hence the `\n`. There are many more variables, such as `%{content_type}`, `%{size_download}` and the timings you'll use in the troubleshooting lesson.

> [!WARNING]
> curl's exit status is 0 as long as it got *any* HTTP response, even a 404 or a 500. In a script, add `-f` (`--fail`): curl then exits with status 22 when the code is 400 or higher, so `curl -f … || echo failed` works as you'd expect.

::exercise[secret-status]

## Methods: -X, -d and -H

A plain curl request is a `GET`. `-d` (`--data`) sends data in the request body and switches the method to `POST`, with `Content-Type: application/x-www-form-urlencoded`. `-X` (`--request`) sets the method by name, and `-H` (`--header`) adds or replaces a header field:

```bash
curl -d 'name=learner' http://peer/status
curl -X DELETE http://peer/index.html
curl -H 'Accept: text/plain' http://peer/status
```

Static files can only be read, so nginx refuses to let you change them with **405 Method Not Allowed**:

```console verify=output
$ curl -s -o /dev/null -w '%{http_code}\n' -d 'name=learner' http://peer/index.html
405
```

Real APIs are built around methods: `GET` reads, `POST` creates, `PUT` replaces, `DELETE` removes. A typical call looks like `curl -X POST -H 'Content-Type: application/json' -d '{"name":"learner"}' https://api.example.com/users`.

> [!TIP]
> Use `-X` only to pick a method that has no option of its own. `-X POST` is redundant with `-d`, and `curl -X HEAD` hangs waiting for a body that never comes: use `-I` for HEAD.

## Redirects and -L

A 3xx response doesn't contain the page you wanted. It contains a `Location:` header that says where the page is now, and the client is expected to make a second request there. Browsers do this silently. **curl doesn't follow redirects unless you add `-L`** (`--location`):

```console verify=output
$ curl -s -o /dev/null -w '%{http_code} %{redirect_url}\n' http://peer/old-page
301 http://peer/index.html
$ curl -sL -o /dev/null -w '%{http_code} %{url_effective} %{num_redirects}\n' http://peer/old-page
200 http://peer/index.html 1
```

Without `-L`, curl stops at the 301 and gives you nginx's small "301 Moved Permanently" HTML page as the body. That's the classic mistake: a script downloads a file, gets status 0 from curl, and the "file" turns out to be a redirect page. With `-L`, curl made a second request to the new location and got a 200. `%{num_redirects}` counts the hops.

Two options save the body to a file:

- `-o file` (`--output`) writes it to the name you choose;
- `-O` (`--remote-name`) uses the last part of the URL as the file name, so `curl -O http://peer/robots.txt` creates `robots.txt`.

> [!NOTE]
> When curl follows a 301, 302 or 303 after a `POST`, it switches to `GET` for the next request, as browsers do. A 307 or 308 tells the client to repeat the same method.

## wget

`wget` is built for downloading. It saves to a file by default, named after the URL, and it **follows redirects by default** (up to 20, set with `--max-redirect`). `-O file` chooses the name, and `-O -` writes to standard output. `-q` (`--quiet`) turns off its log:

```console verify=output
$ wget -qO- http://peer/robots.txt
User-agent: *
Disallow: /secret
```

`--spider` asks whether a URL exists without downloading anything, which is handy for checking links in a script. wget's exit status tells you the result: 0 for success and 8 when the server answered with an error, such as a 404:

```console verify=output exit=8
$ wget -q --spider http://peer/no-such-page
```

Run `wget http://peer/old-page` without `-q` once: the log shows the `301 Moved Permanently`, the `Location: … [following]` line and the second request.

::exercise[follow-redirect]

## What you learned

- An HTTP exchange is a request (method, path, headers, body) and a response (status line, headers, body). `curl -v` shows both.
- `curl -I` asks for the headers, `-i` adds them to the output, and `-w '%{http_code}'` prints just the status code.
- Status codes come in five classes: 2xx success, 3xx redirection, 4xx client error and 5xx server error.
- `-d`, `-X` and `-H` change the method, body and headers. `-o` and `-O` save to a file.
- curl follows redirects only with `-L`. wget follows them by default, and `wget --spider` checks that a URL exists.
