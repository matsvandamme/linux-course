set -euo pipefail
cd /home/learner/lessons/gdb/ledger
# Diagnose with gdb: where does it crash, and what was it looking up?
out=$(DEBUGINFOD_URLS= gdb -q -batch -ex run -ex 'bt 1' --args ./ledger orders.txt 2>&1 || true)
frame=$(printf '%s\n' "$out" | grep '^#0 ')
fn=$(printf '%s\n' "$frame" | sed -E 's/^#0 +(0x[0-9a-f]+ in )?([A-Za-z_0-9]+) \(.*/\2/')
key=$(printf '%s\n' "$frame" | sed -n 's/.*"\([^"]*\)".*/\1/p')
printf 'function: %s\nkey: %s\n' "$fn" "$key" > diagnosis.txt
# Fix: restore the NULL check by writing the correct program.
cat > ledger.c <<'C'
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
    if (r == NULL)
        return 0;
    return r->cents * qty;
}

/* Unknown customers get no loyalty discount; a tier is worth 5%. */
static int tier_percent(const char *name) {
    const struct customer *c = find_customer(name);
    if (c == NULL)
        return 0;
    return c->tier * 5;
}

/* Unknown discount codes are worth nothing. */
static int code_percent(const char *code) {
    const struct code *k = find_code(code);
    if (k == NULL)
        return 0;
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
