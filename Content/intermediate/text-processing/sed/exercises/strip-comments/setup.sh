set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace sed
ws=$LEARNER_HOME/lessons/sed

# The exercise input: an sshd-style config with comments, indented comments,
# empty lines and lines holding only spaces or tabs.
store=/var/lib/linuxcourse/text-processing
orig=$store/sed-sshd.conf
install -d -m 700 "$store"
if [ ! -s "$orig" ]; then
    settings=('Port 22' 'PermitRootLogin no' 'PasswordAuthentication no' 'PubkeyAuthentication yes'
              'X11Forwarding no' 'MaxAuthTries 3' 'ClientAliveInterval 300' 'AllowUsers learner deploy'
              'Banner /etc/issue.net # shown before login' 'LogLevel VERBOSE')
    comments=('# Sample sshd configuration' '#Port 2222' '# Only keys, no passwords:' '#   UseDNS no'
              '    # indented comment' $'\t# tab-indented comment' '# See sshd_config(5)')
    blanks=('' '' '   ' $'\t')
    {
        printf '%s\n' '# sshd.conf for the course server'
        printf '%s\n' "${settings[@]}" "${comments[@]}" "${blanks[@]}" | shuf
    } > "$orig"
    chmod 600 "$orig"
fi
if [ ! -f "$ws/sshd.conf" ]; then
    install -m 644 -o learner -g learner "$orig" "$ws/sshd.conf"
fi
