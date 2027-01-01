#ifndef _HELLOTRACK_H
#define _HELLOTRACK_H
#include <stdint.h>
#include <windows.h>
#include "windivert.h"

/*
 * Tracking of TLS ClientHello messages which do not fit into a single packet.
 *
 * Modern browsers send ClientHello of ~1800 bytes with extensions in random
 * order, so the host name is often located in the second packet. The first
 * packet is held for a short time until the host name is known.
 */

typedef struct hello_key {
    uint32_t srcip[4];
    uint32_t dstip[4];
    uint16_t srcport;
    uint16_t dstport;
} hello_key_t;

enum hello_result_e {
    HELLO_NONE = 0, // not a part of the tracked ClientHello, handle as usual
    HELLO_HELD,     // the packet is stored, it should not be sent now
    HELLO_MATCH     // retransmission of the packet which has already been matched
};

/* Is it a beginning of ClientHello which continues in the next packet? */
int hello_is_partial(const char *data, unsigned int data_len);

/* Call for partial ClientHello without a host name in it.
 * next_max is a maximum payload size of the next packet we're able to receive, 0 if unlimited.
 */
enum hello_result_e hello_begin(HANDLE w_filter, const hello_key_t *key, uint32_t seq,
                                const char *packet, UINT packet_len, UINT data_len,
                                const WINDIVERT_ADDRESS *addr, unsigned int next_max);

/* Call for every outbound data packet. If HELLO_HELD is returned, *data is set to
 * everything received so far, and *complete is set if nothing more is expected.
 */
enum hello_result_e hello_continue(HANDLE w_filter, const hello_key_t *key, uint32_t seq,
                                   const char *packet, UINT packet_len, UINT data_len,
                                   const WINDIVERT_ADDRESS *addr,
                                   const char **data, unsigned int *total_len, int *complete);

/* Finish with the ClientHello from the last hello_continue() call.
 * match = 1: the first packet will be returned by hello_next_packet() with *forced set,
 * the others will be sent unmodified after it. match = 0: send everything unmodified.
 */
void hello_decide(HANDLE w_filter, int match);

/* WinDivertRecv() replacement. */
BOOL hello_next_packet(HANDLE w_filter, char *packet, UINT packet_size, UINT *packet_len,
                       WINDIVERT_ADDRESS *addr, int *forced);
#endif
