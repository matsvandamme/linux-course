# Local mail

Long before chat apps, Unix systems talked to their administrators by mail, and they still do: cron mails the output of jobs, `sudo` can report misuse, and monitoring tools send alerts. In this lesson you run **Postfix**, the mail server Ubuntu installs by default, in its simplest form: delivering mail between users of one machine. Along the way you meet the parts every mail system has, and the reasons internet mail needs much more.

## Who does what: MUA, MTA, MDA

Mail passes through three kinds of program:

- The **MUA** (*mail user agent*) is what you write and read mail with: Thunderbird, a webmail page, or here the command-line `mail`.
- The **MTA** (*mail transfer agent*) accepts messages, queues them and moves them towards their destination, talking **SMTP** (*Simple Mail Transfer Protocol*, TCP port 25) to other MTAs. Postfix is an MTA.
- The **MDA** (*mail delivery agent*) puts a message into the recipient's mailbox. Postfix brings its own, the `local` delivery agent.

On one machine, the journey is short: `mail` hands the message to Postfix's `sendmail` command, which drops it into the queue directory `/var/spool/postfix/maildrop`. The Postfix daemons pick it up, decide where it goes, and the `local` agent appends it to the recipient's mailbox file, `/var/mail/<user>`.

## A local-only Postfix

Ubuntu asked a question when Postfix was installed, and this environment answered *Local only*. `postconf` shows the resulting settings (`postconf -n` lists everything that differs from the defaults):

```console verify=output
$ postconf myhostname mydestination
myhostname = localhost
mydestination = linuxcourse, $myhostname, localhost, localhost.localdomain, localhost
$ postconf alias_maps inet_interfaces default_transport
alias_maps = hash:/etc/aliases
inet_interfaces = loopback-only
default_transport = error
```

- `myhostname` is the mail system's own name; mail you send gets `@localhost` as its sender domain.
- `mydestination` lists the domains this machine delivers **locally**: mail to `learner`, `learner@localhost` or `learner@linuxcourse` ends up in `/var/mail/learner`.
- `alias_maps` is where Postfix looks up aliases, before it looks for a user.
- `inet_interfaces = loopback-only` means the SMTP server would only listen on `127.0.0.1` and `::1`.
- `default_transport = error` is what makes this "local only": mail for any other domain is bounced straight back instead of sent out.

Postfix's configuration lives in `/etc/postfix/main.cf`. After changing it, run `sudo postfix reload`.

## The queue, and starting Postfix

Like the other services in this module, Postfix isn't running yet. Mail can still be *submitted*, but it waits in the queue:

```console verify=output exit=69
$ echo "Is anybody there?" | mail -s "Hello queue" learner
$ mailq
postqueue: fatal: Queue report unavailable - mail system is down (Connect to the Postfix showq service: Connection refused)
```

`mail -s` sets the subject and reads the body from standard input. (On a machine where Postfix has never been started, `mail` also prints `postdrop: warning: unable to look up public/pickup`: the FIFO that wakes up the `pickup` daemon is created at the first start. The message is queued all the same.) `mailq` (the same as `postqueue -p`) asks the running Postfix for a list of queued messages, so with Postfix down it can only complain. The message is there, though, as a file in the maildrop directory. Start Postfix, and it's delivered:

```console verify=output
$ sudo find /var/spool/postfix/maildrop -type f | wc -l
1
$ sudo postfix start
postfix/postlog: starting the Postfix mail system
$ until [ -s /var/mail/learner ]; do sleep 1; done
$ grep '^Subject:' /var/mail/learner
Subject: Hello queue
```

`postfix start` launches the `master` daemon, which starts the others as needed: `pickup` collects new messages from maildrop, `cleanup` tidies their headers, `qmgr` (the queue manager) schedules delivery, and `local` delivers. `sudo postfix stop` stops them all, and `postfix status` tells you whether they're running.

When Postfix *is* running, `mailq` usually prints `Mail queue is empty`, because local delivery takes a fraction of a second. Messages that can't be delivered yet wait in the **deferred** queue and are retried; `mailq` shows them with the reason, `sudo postqueue -f` retries them all now, and `sudo postsuper -d <queue-id>` deletes one.

## The mailbox

`/var/mail/learner` is a single text file in **mbox** format: messages one after another, each starting with a `From ` line. Postfix added headers that record the delivery:

```console verify=output
$ grep -E '^(Return-Path|X-Original-To|Delivered-To|To|Subject):' /var/mail/learner
Return-Path: <learner@localhost>
X-Original-To: learner
Delivered-To: learner@localhost
To: learner@localhost
Subject: Hello queue
```

To read your mail interactively, run `mail` without arguments. It lists your messages; type a message number to read it, `d` to delete the current one, `h` for the list again, and `q` to quit. When you quit with `q`, messages you've read are moved out of `/var/mail/learner` into `~/mbox`. Quit with `x` instead to leave everything as it was.

::exercise[mail-yourself]

## Aliases

An **alias** is a local address that isn't a user: `postmaster`, `webmaster` or `helpdesk`, redirected to real people. Postfix reads them from `/etc/aliases`, one `name: target` per line, where a target can be a user, a full address, several of those separated by commas, a `/file/name` or a `|command`:

```console verify=output
$ cat /etc/aliases
# See man 5 aliases for format
postmaster:    root
$ postalias -q postmaster hash:/etc/aliases
root
```

`hash:/etc/aliases` in `alias_maps` doesn't mean the text file: it means the indexed database **`/etc/aliases.db`** built from it. After editing `/etc/aliases`, run `sudo newaliases` to rebuild the database, or Postfix won't see the change. `postalias -q name hash:/etc/aliases` looks a name up exactly as Postfix will.

> [!TIP]
> Every mail system must accept mail for `postmaster` (RFC 5321 requires it), which is why Ubuntu's `/etc/aliases` starts with that line. Point `root` at a real person, too: `root: alice`.

::exercise[helpdesk-alias]

## Internet mail needs more

Try to mail another domain:

```console verify=output
$ echo "Hello, world" | mail -s "Far away" someone@example.com
$ until grep '^Subject: Undelivered' /var/mail/learner >/dev/null; do sleep 1; done
$ grep -E '^(Action|Status):' /var/mail/learner
Action: failed
Status: 5.0.0
```

The `error` transport bounced it at once, and Postfix sent you a **bounce** (a *delivery status notification*): "Undelivered Mail Returned to Sender", with the reason and your original message attached. A status starting with 5 is permanent; 4 would mean "temporary, will retry".

On a real mail server, Postfix would instead look up the destination domain's **MX** records in DNS (the ones you published with dnsmasq in the DNS lesson), connect to that host on port 25 and hand the message over with SMTP. But SMTP lets anyone claim any sender address, so receiving servers today check much more before they accept a message:

- **SPF** (RFC 7208): a TXT record such as `v=spf1 mx -all` lists the servers allowed to send mail for a domain;
- **DKIM** (RFC 6376): the sending server signs each message, and publishes the public key in DNS;
- **DMARC** (RFC 7489): a policy record telling receivers what to do when SPF and DKIM fail, and where to send reports;
- a **reverse DNS** (PTR) record for the sending address that matches the server's name, and TLS on the SMTP connection.

Without them, your mail lands in spam folders or is refused.

> [!LIMITATION]
> This environment has no internet connection and Postfix is configured as local only, so mail can't leave the machine here. Real mail servers also need a public IP address with port 25 open, and many home and cloud networks block that port.

## What you learned

- The MUA (`mail`) writes and reads, the MTA (Postfix) queues and transfers with SMTP, and the MDA (`local`) delivers into `/var/mail/<user>`.
- `mydestination` decides which domains are delivered locally; `default_transport = error` keeps a local-only system from sending anything out.
- Without systemd, `sudo postfix start` and `stop` control Postfix; `mailq` (`postqueue -p`) lists the queue.
- Aliases live in `/etc/aliases`, but Postfix reads `/etc/aliases.db`: run `sudo newaliases` after every change.
- Internet mail relies on DNS MX records, and on SPF, DKIM, DMARC and reverse DNS for receivers to trust it.
