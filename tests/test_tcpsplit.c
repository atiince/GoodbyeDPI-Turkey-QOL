/* Offline test of src/tcpsplit.c, no driver or administrator rights needed:
 *   gcc -Wall -Wextra -Isrc tests/test_tcpsplit.c src/tcpsplit.c -o test_tcpsplit && ./test_tcpsplit
 */
#include <stdio.h>
#include <stdint.h>
#include <string.h>
#include "tcpsplit.h"

static int failed = 0;
#define CHECK(cond) do { \
    if (!(cond)) { printf("FAIL line %d: %s\n", __LINE__, #cond); failed++; } \
} while (0)

#define DATA_LEN 1448u
#define BASE_SEQ 0xFFFFFFF0u /* SEQ wraps around inside of the packet */

static unsigned int be16(const unsigned char *p) { return (unsigned)p[0] << 8 | p[1]; }
static uint32_t be32(const unsigned char *p) { return (uint32_t)be16(p) << 16 | be16(p + 2); }

/* Put the segment into the stream like the receiver does.
 * last_wins = 1: new data replaces the old one (Unix), 0: old data is kept (Windows). */
static void receive(unsigned char *stream, unsigned char *have, const char *pkt, unsigned int len,
                    unsigned int tcp_off, unsigned int hdr, int last_wins) {
    uint32_t pos = be32((const unsigned char *)pkt + tcp_off + 4) - BASE_SEQ;
    for (unsigned int i = 0; i < len - hdr; i++) {
        CHECK(pos + i < DATA_LEN);
        if (pos + i >= DATA_LEN) return;
        if (!have[pos + i] || last_wins) stream[pos + i] = (unsigned char)pkt[hdr + i];
        have[pos + i] = 1;
    }
}

static void test_split(int v6, unsigned int split, unsigned int ovl, enum seqovl_fill_e fill) {
    unsigned int tcp_off = v6 ? 40 : 20, hdr = tcp_off + 32; /* TCP header with options */
    unsigned char pkt[1600] = {0};
    char first[1600], second[1600];

    pkt[0] = v6 ? 0x60 : 0x45;
    for (int i = 0; i < 4; i++) pkt[tcp_off + 4 + i] = (unsigned char)(BASE_SEQ >> (24 - 8 * i));
    pkt[tcp_off + 12] = 0x80;
    for (unsigned int i = 0; i < DATA_LEN; i++) pkt[hdr + i] = (unsigned char)(i * 7 + 1) | 1;

    unsigned int l2 = tcp_build_segment(second, sizeof(second), (char *)pkt, hdr + DATA_LEN,
                                        tcp_off, hdr, v6, split, DATA_LEN, ovl, fill);
    unsigned int l1 = tcp_build_segment(first, sizeof(first), (char *)pkt, hdr + DATA_LEN,
                                        tcp_off, hdr, v6, 0, split, 0, fill);
    CHECK(l1 == hdr + split);
    CHECK(l2 == hdr + DATA_LEN - split + ovl);
    CHECK(l2 <= hdr + DATA_LEN); /* never bigger than the original: fits MTU */
    unsigned char *u = (unsigned char *)second;
    CHECK(v6 ? be16(u + 4) == l2 - 40 : be16(u + 2) == l2);
    CHECK(memcmp(second + tcp_off + 8, pkt + tcp_off + 8, hdr - tcp_off - 8) == 0);

    for (int last_wins = 0; last_wins <= 1; last_wins++) {
        unsigned char stream[DATA_LEN] = {0}, have[DATA_LEN] = {0};
        receive(stream, have, second, l2, tcp_off, hdr, last_wins);
        receive(stream, have, first, l1, tcp_off, hdr, last_wins);
        int intact = memcmp(stream, pkt + hdr, DATA_LEN) == 0;
        /* Zero fill is known to break servers which keep the old data */
        CHECK(intact == (last_wins || ovl == 0 || fill == SEQOVL_FILL_SAME));
    }
}

static void check_host(const char *host, unsigned int expected) {
    unsigned int r = host_middle_offset(host, (unsigned int)strlen(host));
    if (r != expected) { printf("FAIL host %s: %u != %u\n", host, r, expected); failed++; }
}

int main(void) {
    for (int v6 = 0; v6 <= 1; v6++)
        for (int fill = 0; fill <= 1; fill++) {
            test_split(v6, 2, 1, (enum seqovl_fill_e)fill);
            test_split(v6, 2, 0, (enum seqovl_fill_e)fill);
            test_split(v6, 300, 299, (enum seqovl_fill_e)fill);
        }

    /* Incorrect arguments must be refused */
    char in[100] = {0}, out[100];
    CHECK(!tcp_build_segment(out, 100, in, 100, 20, 40, 0, 2, 60, 3, SEQOVL_FILL_ZERO));
    CHECK(!tcp_build_segment(out, 100, in, 100, 20, 40, 0, 2, 61, 1, SEQOVL_FILL_ZERO));
    CHECK(!tcp_build_segment(out, 100, in, 100, 20, 40, 0, 2, 2, 1, SEQOVL_FILL_ZERO));
    CHECK(!tcp_build_segment(out, 50, in, 100, 20, 40, 0, 2, 60, 1, SEQOVL_FILL_ZERO));
    CHECK(!tcp_build_segment(out, 100, in, 30, 20, 40, 0, 2, 60, 1, SEQOVL_FILL_ZERO));

    check_host("discord.com", 3);
    check_host("www.discord.com", 7);
    check_host("updates.discord.com", 11);
    check_host("localhost", 4);
    check_host("x.com", 0);

    puts(failed ? "FAILED" : "OK");
    return failed != 0;
}
