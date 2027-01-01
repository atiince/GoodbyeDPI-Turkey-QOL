/*
 * TCP segment building with sequence overlap.
 *
 * This file has no dependency on Windows or WinDivert, so it could be tested
 * offline (see tests/test_tcpsplit.c).
 */
#include <stdint.h>
#include <string.h>
#include "tcpsplit.h"

static uint32_t get_be32(const unsigned char *p) {
    return ((uint32_t)p[0] << 24) | ((uint32_t)p[1] << 16) |
           ((uint32_t)p[2] << 8) | (uint32_t)p[3];
}

static void put_be32(unsigned char *p, uint32_t value) {
    p[0] = (unsigned char)(value >> 24);
    p[1] = (unsigned char)(value >> 16);
    p[2] = (unsigned char)(value >> 8);
    p[3] = (unsigned char)value;
}

static void put_be16(unsigned char *p, unsigned int value) {
    p[0] = (unsigned char)(value >> 8);
    p[1] = (unsigned char)value;
}

unsigned int tcp_build_segment(char *out, unsigned int out_size,
                               const char *packet, unsigned int packet_len,
                               unsigned int tcp_offset, unsigned int header_len,
                               int is_ipv6,
                               unsigned int start, unsigned int end,
                               unsigned int overlap, enum seqovl_fill_e fill) {
    const unsigned int ipv6_header_len = 40;
    unsigned char *uout = (unsigned char *)out;
    unsigned int new_len;

    if (header_len > packet_len || tcp_offset + 20 > header_len)
        return 0;
    if (start >= end || end > packet_len - header_len || overlap > start)
        return 0;
    if (is_ipv6 && header_len < ipv6_header_len)
        return 0;

    new_len = header_len + overlap + (end - start);
    if (new_len > out_size || new_len > 0xFFFF)
        return 0;

    memcpy(out, packet, header_len);
    if (fill == SEQOVL_FILL_SAME)
        memcpy(out + header_len, packet + header_len + start - overlap, overlap);
    else
        memset(out + header_len, 0, overlap);
    memcpy(out + header_len + overlap, packet + header_len + start, end - start);

    if (is_ipv6)
        put_be16(&uout[4], new_len - ipv6_header_len); // Payload Length
    else
        put_be16(&uout[2], new_len);                   // Total Length

    put_be32(&uout[tcp_offset + 4],
             get_be32(&uout[tcp_offset + 4]) + start - overlap);
    return new_len;
}

unsigned int host_middle_offset(const char *host, unsigned int host_len) {
    unsigned int label_end = host_len;
    unsigned int label_start;

    // Skip the top-level domain
    for (unsigned int i = host_len; i > 0; i--) {
        if (host[i - 1] == '.') {
            label_end = i - 1;
            break;
        }
    }
    label_start = label_end;
    while (label_start > 0 && host[label_start - 1] != '.')
        label_start--;

    return label_start + (label_end - label_start) / 2;
}
