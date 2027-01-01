#ifndef _TCPSPLIT_H
#define _TCPSPLIT_H

// What to put into the overlapping bytes of a segment
enum seqovl_fill_e {
    SEQOVL_FILL_ZERO = 0, // zero bytes: DPI sees wrong data, breaks Windows-based servers
    SEQOVL_FILL_SAME = 1  // the same bytes as in the original data: safe for any server
};

/* Copy bytes [start; end) of the TCP payload of the packet into a new packet,
 * prepended with `overlap` bytes which cover the data right before `start`.
 *
 * header_len is a total length of IP and TCP headers, tcp_offset is an offset
 * of the TCP header. Lengths and SEQ are updated, checksums are NOT.
 *
 * Returns the length of the new packet, or 0 if the arguments are incorrect.
 */
unsigned int tcp_build_segment(char *out, unsigned int out_size,
                               const char *packet, unsigned int packet_len,
                               unsigned int tcp_offset, unsigned int header_len,
                               int is_ipv6,
                               unsigned int start, unsigned int end,
                               unsigned int overlap, enum seqovl_fill_e fill);

/* Offset of the middle of the second-level domain label inside the host name:
 * "www.discord.com" -> between "dis" and "cord".
 */
unsigned int host_middle_offset(const char *host, unsigned int host_len);
#endif
