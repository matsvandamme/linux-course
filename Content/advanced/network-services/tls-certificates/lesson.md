# TLS certificates with OpenSSL

When your browser shows a padlock, two things happened: the connection was encrypted with **TLS**, and the server proved its identity with a **certificate** that someone your browser trusts had signed. In this lesson you play every part yourself with `openssl`: you create keys, request a certificate, run a small certificate authority, sign a server certificate, and make nginx serve HTTPS with it.

## Keys come in pairs

TLS rests on **asymmetric** (public-key) cryptography. A key pair has two halves:

- the **private key** stays secret on the server; with it the server can *sign* data;
- the **public key** can be given to anyone; with it they can *check* those signatures.

During the TLS handshake the server signs data with its private key, which proves it holds the key that belongs to the public key in its certificate. The two sides then agree on fresh session keys and encrypt the traffic with fast symmetric ciphers.

Work in a `demo` folder inside your lesson folder for the examples. `openssl genpkey` generates a private key (`-quiet` hides the progress dots it otherwise prints):

```console verify=output
$ mkdir -p ~/lessons/tls-certificates/demo && cd ~/lessons/tls-certificates/demo
$ openssl genpkey -quiet -algorithm RSA -pkeyopt rsa_keygen_bits:2048 -out demo-ca.key
$ openssl pkey -in demo-ca.key -noout -text | head -n 1
Private-Key: (2048 bit, 2 primes)
$ ls -l demo-ca.key | cut -d ' ' -f 1
-rw-------
```

The key is a PEM file: Base64 text between `-----BEGIN PRIVATE KEY-----` lines. `genpkey` created it readable by you alone, and it should stay that way. `openssl pkey -pubout` derives the public half from it.

## Certificates: X.509

A **certificate** binds a public key to a name, and is signed by an **issuer** who vouches for that binding. The format is X.509 (RFC 5280). Its most important fields:

| Field | Meaning |
|---|---|
| Subject | who the certificate is for, as a *distinguished name*, e.g. `CN = www.lab.test` |
| Issuer | who signed it |
| Validity | *Not Before* and *Not After*: outside these dates it's rejected |
| Serial Number | unique among the issuer's certificates |
| Subject Public Key Info | the public key itself |
| Extensions | e.g. **Basic Constraints** (`CA:TRUE` or `CA:FALSE`), **Key Usage**, and **Subject Alternative Name** (SAN), the host names the certificate is valid for |

> [!WARNING]
> Clients check the host name against the **subjectAltName**, not the CN. Browsers ignore the CN altogether, and RFC 9525 no longer allows clients to rely on it. A certificate without a SAN entry for the name you connect to fails, however good its CN looks.

## A private certificate authority

Public CAs are trusted because their root certificates ship with your operating system and browser (on Ubuntu, in `/etc/ssl/certs`). Inside a company or a lab you can be your own CA: anyone who installs your root certificate will trust what you sign.

A **root certificate** is self-signed: subject and issuer are the same, and it's signed with its own key. `openssl req -x509` makes one directly:

```console verify=output
$ cd ~/lessons/tls-certificates/demo
$ openssl req -x509 -new -key demo-ca.key -subj "/CN=Demo Root CA" -days 3650 -out demo-ca.crt
$ openssl x509 -in demo-ca.crt -noout -subject -issuer
subject=CN = Demo Root CA
issuer=CN = Demo Root CA
$ openssl x509 -in demo-ca.crt -noout -ext basicConstraints
X509v3 Basic Constraints: critical
    CA:TRUE
```

- `-new` creates a new request, `-x509` turns it straight into a self-signed certificate instead of a request;
- `-key` signs with the existing key, `-subj` gives the subject without asking questions, `-days` sets the validity;
- `CA:TRUE` comes from the `v3_ca` section of Ubuntu's `/etc/ssl/openssl.cnf`, and marks the certificate as allowed to sign others.

::exercise[private-ca]

## Requesting and signing a server certificate

A server never hands its private key to the CA. Instead it sends a **certificate signing request** (CSR): its public key and the subject it wants, signed with its private key to prove it holds that key.

```console verify=output
$ cd ~/lessons/tls-certificates/demo
$ openssl genpkey -quiet -algorithm RSA -pkeyopt rsa_keygen_bits:2048 -out demo.key
$ openssl req -new -key demo.key -subj "/CN=demo.lab.test" -out demo.csr
$ openssl req -in demo.csr -noout -subject -verify
Certificate request self-signature verify OK
subject=CN = demo.lab.test
```

The CA decides what goes into the certificate, including the extensions. `openssl x509 -req` doesn't copy extensions from the CSR by default, so write them in an extension file (the syntax is in `man 5 x509v3_config`):

```text
basicConstraints = CA:FALSE
keyUsage = digitalSignature, keyEncipherment
extendedKeyUsage = serverAuth
subjectAltName = DNS:demo.lab.test
```

`CA:FALSE` stops this certificate from signing others, `extendedKeyUsage = serverAuth` limits it to TLS servers, and `subjectAltName` lists the names (`DNS:`, or `IP:` for addresses). Create the file and sign:

```console verify=output
$ cd ~/lessons/tls-certificates/demo
$ printf '%s\n' 'basicConstraints = CA:FALSE' 'keyUsage = digitalSignature, keyEncipherment' 'extendedKeyUsage = serverAuth' 'subjectAltName = DNS:demo.lab.test' > demo.ext
$ openssl x509 -req -in demo.csr -CA demo-ca.crt -CAkey demo-ca.key -CAcreateserial -days 365 -extfile demo.ext -out demo.crt
Certificate request self-signature ok
subject=CN = demo.lab.test
$ openssl x509 -in demo.crt -noout -issuer -ext subjectAltName
issuer=CN = Demo Root CA
X509v3 Subject Alternative Name: 
    DNS:demo.lab.test
```

`-CA` and `-CAkey` are the signing certificate and key. `-CAcreateserial` keeps the last serial number in `demo-ca.srl`, creating it the first time, so each certificate gets a unique serial.

## Inspecting and verifying

`openssl x509 -text -noout` prints every field of a certificate in readable form: serial, issuer, validity dates, subject, key and extensions. Read your certificate in full; the serial and dates are different every time:

```bash
openssl x509 -in ~/lessons/tls-certificates/demo/demo.crt -text -noout | less
```

`openssl verify` checks a certificate against the CAs you trust: the signature, the validity dates and the CA flags along the way.

```console verify=output
$ cd ~/lessons/tls-certificates/demo
$ openssl verify -CAfile demo-ca.crt demo.crt
demo.crt: OK
```

Without `-CAfile`, only the system's public CAs are trusted, and your private CA isn't one of them:

```console verify=output exit=2
$ cd ~/lessons/tls-certificates/demo
$ openssl verify demo.crt
CN = demo.lab.test
error 20 at 0 depth lookup: unable to get local issuer certificate
error demo.crt: verification failed
```

Error 20 is the one you'll meet most: the verifier couldn't find who signed the certificate.

### Chains

Public CAs don't sign servers with their root key; it's kept offline. They sign with an **intermediate** CA, which the root signed. The client then needs the whole **chain**: server certificate → intermediate → root. It has the root already, so the server must send its own certificate *and* the intermediates. In nginx, `ssl_certificate` points at one file containing the server certificate first, then the intermediates. To verify such a chain by hand, give the intermediates with `openssl verify -CAfile root.crt -untrusted intermediate.crt server.crt`. A server that forgets the intermediate often works in one browser (which has cached it) and fails everywhere else.

::exercise[server-cert]

## HTTPS in nginx

A TLS server block adds `ssl` to `listen` and names the certificate and key:

```text
server {
    listen 8443 ssl;
    server_name www.lab.test localhost;

    ssl_certificate     /home/learner/lessons/tls-certificates/server.crt;
    ssl_certificate_key /home/learner/lessons/tls-certificates/server.key;

    root /var/www/html;
    index index.html index.nginx-debian.html;
}
```

The master process reads the key as root when it starts or reloads, so the key can stay readable by its owner only. On a real server it would live in `/etc/ssl/private` or `/etc/nginx`, owned by root with mode `600`. HTTPS normally uses port 443; this lesson uses 8443.

Test from the client side with `curl`. `--cacert` makes curl trust your CA, and `--resolve name:port:address` connects to `127.0.0.1` while still asking for, and checking, the name `www.lab.test`:

```bash
curl --cacert ~/lessons/tls-certificates/ca.crt --resolve www.lab.test:8443:127.0.0.1 https://www.lab.test:8443/
```

Without `--cacert`, curl stops with `curl: (60) SSL certificate problem: unable to get local issuer certificate`. Connect as `https://127.0.0.1:8443/` and it stops with `no alternative certificate subject name matches target host name '127.0.0.1'`, because the certificate has no `IP:127.0.0.1` entry. Both are TLS doing its job.

`openssl s_client` shows the handshake from the inside: the certificate chain the server sent, the protocol and cipher, and the verification result. `-servername` sends the host name (SNI), which servers use to pick a certificate:

```bash
openssl s_client -connect 127.0.0.1:8443 -servername www.lab.test -CAfile ~/lessons/tls-certificates/ca.crt -brief </dev/null
```

With your setup it reports `Verification: OK` and `Verified peername: www.lab.test`, along with the TLS version (1.3 here).

::exercise[https-site]

## Real certificates: ACME and Let's Encrypt

A private CA is right for labs and internal services, but browsers on other machines won't trust it. For public sites you get certificates from a public CA, and most sites use **Let's Encrypt**, a free CA that issues certificates automatically over **ACME** (RFC 8555):

1. An ACME client on your server (such as `certbot`) creates an account key and asks for a certificate for your domain.
2. The CA sets a **challenge** to prove you control the domain: for **HTTP-01**, serve a given token at `http://your.domain/.well-known/acme-challenge/<token>` on port 80; for **DNS-01**, publish a TXT record at `_acme-challenge.your.domain`.
3. The CA checks the challenge from several places on the internet, then signs your CSR.
4. The client installs the certificate and reloads the web server, and repeats all this automatically before the certificate expires. Public certificates are deliberately short-lived, which is why renewal must be automated.

> [!LIMITATION]
> This environment has no internet connection, and the CA must be able to reach your server or your DNS, so ACME can't be demonstrated here. Everything else (keys, CSRs, chains, nginx configuration) works exactly as in this lesson.

## What you learned

- A private key signs and the public key verifies; a certificate binds a public key to names in its **subjectAltName**, signed by an issuer.
- `openssl genpkey` makes keys, `openssl req -new` makes CSRs, `openssl req -x509` makes a self-signed root, and `openssl x509 -req -CA … -extfile …` signs a certificate with the extensions you choose.
- `openssl x509 -text -noout` inspects a certificate and `openssl verify -CAfile` checks it; error 20 means the issuer isn't trusted or the chain is incomplete.
- nginx serves HTTPS with `listen … ssl`, `ssl_certificate` (certificate, then intermediates) and `ssl_certificate_key`; `curl --cacert` and `openssl s_client` test it.
- Public sites get short-lived certificates automatically through ACME, for example from Let's Encrypt.
