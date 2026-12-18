set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace text-tools
ws=$LEARNER_HOME/lessons/text-tools

# A user export: id,name,email,team. Some e-mail addresses were typed in capitals.
if [ ! -f "$ws/users.csv" ]; then
    cat > "$ws/users.csv" <<'CSV'
101,Amira Haddad,Amira.Haddad@Example.com,support
102,Bruno Costa,bruno.costa@example.com,sales
103,Chen Wei,CHEN.WEI@EXAMPLE.COM,it
104,Dana Novak,dana.novak@example.com,finance
105,Eli Cohen,Eli.Cohen@example.com,it
106,Fatima Diallo,fatima.diallo@EXAMPLE.com,support
107,Goran Petrovic,goran.petrovic@example.com,sales
108,Hana Sato,HANA.SATO@example.com,marketing
CSV
    chown learner:learner "$ws/users.csv"
fi
