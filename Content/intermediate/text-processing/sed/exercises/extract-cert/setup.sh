set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace sed
ws=$LEARNER_HOME/lessons/sed

# Small fixed files for the lesson's examples.
printf '%s\n' '# servers' 'web1 10.0.0.11 up' 'web2 10.0.0.12 down' 'db1 10.0.0.21 up' 'cache1 10.0.0.31 down' '# end' > "$ws/servers.txt"
chown learner:learner "$ws/servers.txt"

# The exercise input: notes with a private key and a certificate in between.
store=/var/lib/linuxcourse/text-processing
orig=$store/sed-bundle.txt
install -d -m 700 "$store"
if [ ! -s "$orig" ]; then
    b64() { head -c 48 /dev/urandom | base64 -w 64; }
    {
        echo "Bundle for $(shuf -n 1 -e shop.example api.example mail.example) (renewed in December)"
        echo "The certificate below replaces last year's certificate."
        echo
        echo "-----BEGIN PRIVATE KEY-----"
        for _ in $(seq 1 $(( RANDOM % 3 + 3 ))); do b64; done
        echo "-----END PRIVATE KEY-----"
        echo
        echo "Install the certificate on both load balancers."
        echo "-----BEGIN CERTIFICATE-----"
        for _ in $(seq 1 $(( RANDOM % 4 + 4 ))); do b64; done
        echo "-----END CERTIFICATE-----"
        echo
        echo "Keep the private key out of version control."
    } > "$orig"
    chmod 600 "$orig"
fi
if [ ! -f "$ws/bundle.txt" ]; then
    install -m 644 -o learner -g learner "$orig" "$ws/bundle.txt"
fi
