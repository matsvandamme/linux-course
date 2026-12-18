set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace gdb
ws=$LEARNER_HOME/lessons/gdb
dir=$ws/ledger
record=/var/lib/linuxcourse/bd-gdb-ledger
ref=/var/lib/linuxcourse/bd-gdb-ledger-ref.c
if [ -f "$record" ] && [ -f "$dir/ledger.c" ]; then
    exit 0
fi

# The correct program, with each NULL check marked G1, G2 or G3.
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cat > "$tmp/template.c" <<'C'
#include <stdio.h>
#include <string.h>

struct rate { const char *category; long cents; };
struct customer { const char *name; int tier; };
struct code { const char *name; int percent; };

static const struct rate rates[] = { {"food", 120}, {"tools", 450}, {"toys", 300} };
static const struct customer customers[] = { {"ann", 2}, {"bob", 0}, {"carl", 1}, {"dora", 3} };
static const struct code codes[] = { {"SAVE10", 10}, {"SAVE20", 20}, {"NONE", 0} };

#define COUNT(a) (sizeof(a) / sizeof((a)[0]))

static const struct rate *find_rate(const char *category) {
    for (size_t i = 0; i < COUNT(rates); i++)
        if (strcmp(rates[i].category, category) == 0)
            return &rates[i];
    return NULL;
}

static const struct customer *find_customer(const char *name) {
    for (size_t i = 0; i < COUNT(customers); i++)
        if (strcmp(customers[i].name, name) == 0)
            return &customers[i];
    return NULL;
}

static const struct code *find_code(const char *name) {
    for (size_t i = 0; i < COUNT(codes); i++)
        if (strcmp(codes[i].name, name) == 0)
            return &codes[i];
    return NULL;
}

/* Unknown categories cost nothing. */
static long line_cost(const char *category, int qty) {
    const struct rate *r = find_rate(category);
    if (r == NULL)                      /*G1*/
        return 0;                       /*G1*/
    return r->cents * qty;
}

/* Unknown customers get no loyalty discount; a tier is worth 5%. */
static int tier_percent(const char *name) {
    const struct customer *c = find_customer(name);
    if (c == NULL)                      /*G2*/
        return 0;                       /*G2*/
    return c->tier * 5;
}

/* Unknown discount codes are worth nothing. */
static int code_percent(const char *code) {
    const struct code *k = find_code(code);
    if (k == NULL)                      /*G3*/
        return 0;                       /*G3*/
    return k->percent;
}

int main(int argc, char **argv) {
    if (argc != 2) {
        fprintf(stderr, "usage: %s orders.txt\n", argv[0]);
        return 2;
    }
    FILE *in = fopen(argv[1], "r");
    if (in == NULL) {
        perror(argv[1]);
        return 1;
    }
    char buf[128];
    long total = 0;
    while (fgets(buf, sizeof buf, in) != NULL) {
        char who[16], category[16], code[16];
        int qty;
        if (sscanf(buf, "%15s %15s %d %15s", who, category, &qty, code) != 4)
            continue;
        long cost = line_cost(category, qty);
        int percent = tier_percent(who) + code_percent(code);
        long net = cost * (100 - percent) / 100;
        printf("%-5s %-8s x%-3d %4ld.%02ld\n", who, category, qty, net / 100, net % 100);
        total += net;
    }
    fclose(in);
    printf("total %ld.%02ld\n", total / 100, total % 100);
    return 0;
}
C

pick=$(( 1 + RANDOM % 3 ))
install -d -m 700 /var/lib/linuxcourse
sed -E 's# */\*G[123]\*/##' "$tmp/template.c" > "$ref"
chmod 600 "$ref"
rm -rf "$dir"
install -d -o learner -g learner "$dir"
# The learner's copy lacks one of the three checks.
grep -v "/\*G$pick\*/" "$tmp/template.c" | sed -E 's# */\*G[123]\*/##' > "$dir/ledger.c"

# Random words that no table knows, one per lookup.
unknown_customer=$(printf 'zed\nyuri\nxena\nwalt\n' | shuf -n 1)
unknown_category=$(printf 'gizmo\nwidget\ngadget\ndoohickey\n' | shuf -n 1)
unknown_code=$(printf 'FREEBIE\nPROMO99\nXMAS\nBOGO\n' | shuf -n 1)
{
    printf 'ann tools 3 SAVE10\n'
    printf 'bob food 12 NONE\n'
    printf 'carl toys 2 SAVE20\n'
    printf 'dora tools 1 NONE\n'
    printf 'bob toys 5 SAVE10\n'
    printf '%s food 4 SAVE10\n' "$unknown_customer"
    printf 'ann %s 6 NONE\n' "$unknown_category"
    printf 'carl food 7 %s\n' "$unknown_code"
} | shuf > "$dir/orders.txt"
case $pick in
    1) fn=line_cost; key=$unknown_category ;;
    2) fn=tier_percent; key=$unknown_customer ;;
    3) fn=code_percent; key=$unknown_code ;;
esac
printf 'function=%s\nkey=%s\n' "$fn" "$key" > "$record"
chmod 600 "$record"
gcc -g -O0 -o "$dir/ledger" "$dir/ledger.c"
chown -R learner:learner "$dir"
