#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# Exercise the driver's real conversion and node lifecycle with fake SMC keys.
set -eu
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
src=applesmc/applesmc.c
{
cat <<'C'
#include <assert.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdlib.h>
#include <stdio.h>
#include <errno.h>
#include <string.h>
typedef int16_t s16;
typedef uint16_t u16;
static struct { char *index[1]; } smcreg;
static s16 raw;
static int error;
static int applesmc_read_s16(char *key, s16 *value)
{
    *value = raw;
    return error;
}

struct attribute { char *name; int mode; };
struct sensor_device_attribute {
    int index;
    struct { void *show, *store; struct attribute attr; } dev_attr;
};
#define scnprintf snprintf
#define kcalloc(n,s,g) calloc(n,s)
#define kfree free
#define sysfs_attr_init(a) ((void)0)
static int active, mask;
#define sysfs_create_file(k,a) (++active, 0)
#define sysfs_remove_file(k,a) (--active)
static int applesmc_has_key(const char *key, bool *present)
{
    assert(!strcmp(key,"F0Sf") || !strcmp(key,"F1Sf"));
    if (error && key[1] == '1') return error;
    *present = mask & (1 << (key[1] - '0'));
    return 0;
}
#define applesmc_show_fan_speed NULL
C
sed -n '
/^static const char \*const fan_speed_fmt/,/^};/p
/^struct applesmc_dev_attr {/,/^};/p
/^struct applesmc_node_group {/,/^};/p
/^static bool applesmc_temp_unavailable(/,/^}/p
/^static int applesmc_read_temp(/,/^}/p
/^static void applesmc_destroy_nodes(/,/^}/p
/^static int applesmc_create_nodes(/,/^}/p
' "$src"
echo 'static struct applesmc_node_group groups[] = {'
sed -n '/{ "fan%d_safe"/,+1p' "$src"
cat <<'C'
    {0}
};
int main(void)
{
    long temp;
    for (int i = 0; i <= 0xffff; i++) {
        raw = (s16)i;
        int rc = applesmc_read_temp(0, &temp);
        if (i >= 0x8000 && i <= 0x8400 && !(i & 255))
            assert(rc == -ENODATA);
        else
            assert(!rc && temp == 250 * (raw >> 6));
    }
    error = -EIO;
    assert(applesmc_read_temp(0, &temp) == -EIO);
    error = 0;
    for (mask = 0; mask < 4; mask++) {
        assert(!applesmc_create_nodes(groups, 2));
        int count = 0;
        for (int i = 0; i < 2; i++) {
            if (!(mask & (1 << i))) continue;
            struct applesmc_dev_attr *node = &groups->nodes[count++];
            assert((node->sda.index & 0xffff) == i);
            assert(!strcmp(node->name, i ? "fan2_safe" : "fan1_safe"));
        }
        assert(active == count && !groups->nodes[count].sda.dev_attr.attr.name);
        applesmc_destroy_nodes(groups);
        assert(!active && !groups->nodes);
    }
    mask = 1;
    error = -EIO;
    assert(applesmc_create_nodes(groups, 2) == -EIO);
    assert(!active && !groups->nodes);
    puts("PASS sp78, optional safe speeds and cleanup");
}
C
} > "$tmp/test.c"
cc -std=gnu11 -Wall -Werror -o "$tmp/test" "$tmp/test.c"
"$tmp/test"
