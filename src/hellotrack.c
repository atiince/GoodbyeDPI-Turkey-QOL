/*
 * Tracking of TLS ClientHello messages which do not fit into a single packet.
 */
#include <stdlib.h>
#include <string.h>
#include "goodbyedpi.h"
#include "hellotrack.h"

#define HELLO_SLOTS        64
#define HELLO_MAX_PACKETS  4
#define HELLO_MAX_DATA     16384
#define HELLO_TIMEOUT_MS   50     // the next packet usually comes in less than 1 ms
#define HELLO_REMEMBER_MS  10000  // how long to remember the decision for retransmissions

enum slot_state_e { SLOT_FREE = 0, SLOT_PENDING, SLOT_MATCHED };

typedef struct hello_slot {
    enum slot_state_e state;
    hello_key_t key;
    uint32_t first_seq;
    uint32_t next_seq;
    unsigned int record_len;  // full length of TLS record with its header
    unsigned int data_len;    // how much of it is already here
    ULONGLONG time;
    int count;
    struct {
        char *buf;
        UINT len;
        UINT data_len;
        WINDIVERT_ADDRESS addr;
    } packets[HELLO_MAX_PACKETS];
} hello_slot_t;

static hello_slot_t slots[HELLO_SLOTS];
static int pending_count = 0;
static hello_slot_t *current = NULL;  // the last one returned by hello_continue()
static hello_slot_t *ready = NULL;    // matched, waiting to be returned and sent
static int ready_first_returned = 0;
static char combined[HELLO_MAX_DATA];

static hello_slot_t *slot_find(const hello_key_t *key) {
    for (int i = 0; i < HELLO_SLOTS; i++) {
        if (slots[i].state != SLOT_FREE && memcmp(&slots[i].key, key, sizeof(*key)) == 0)
            return &slots[i];
    }
    return NULL;
}

/* Send stored packets starting from `from` as is, free the memory. */
static void slot_release(HANDLE w_filter, hello_slot_t *slot, int from, enum slot_state_e new_state) {
    for (int i = 0; i < slot->count; i++) {
        if (i >= from)
            WinDivertSend(w_filter, slot->packets[i].buf, slot->packets[i].len,
                          NULL, &slot->packets[i].addr);
        free(slot->packets[i].buf);
        slot->packets[i].buf = NULL;
    }
    slot->count = 0;
    if (slot->state == SLOT_PENDING)
        pending_count--;
    slot->state = new_state;
}

static int slot_add(hello_slot_t *slot, const char *packet, UINT packet_len, UINT data_len,
                    const WINDIVERT_ADDRESS *addr) {
    char *buf;
    if (slot->count >= HELLO_MAX_PACKETS || slot->data_len + data_len > HELLO_MAX_DATA)
        return FALSE;
    buf = malloc(packet_len);
    if (!buf)
        return FALSE;
    memcpy(buf, packet, packet_len);
    slot->packets[slot->count].buf = buf;
    slot->packets[slot->count].len = packet_len;
    slot->packets[slot->count].data_len = data_len;
    slot->packets[slot->count].addr = *addr;
    slot->count++;
    slot->data_len += data_len;
    slot->next_seq += data_len;
    return TRUE;
}

static void flush_pending(HANDLE w_filter, ULONGLONG min_age) {
    const ULONGLONG now = GetTickCount64();
    for (int i = 0; pending_count && i < HELLO_SLOTS; i++) {
        if (slots[i].state == SLOT_PENDING && now - slots[i].time >= min_age)
            slot_release(w_filter, &slots[i], 0, SLOT_FREE);
    }
}

int hello_is_partial(const char *data, unsigned int data_len) {
    const unsigned char *d = (const unsigned char *)data;
    return data_len >= 6 && d[0] == 0x16 && d[1] == 0x03 && d[2] <= 0x03 &&
           d[5] == 0x01 && data_len < 5u + ((unsigned int)d[3] << 8 | d[4]);
}

enum hello_result_e hello_begin(HANDLE w_filter, const hello_key_t *key, uint32_t seq,
                                const char *packet, UINT packet_len, UINT data_len,
                                const WINDIVERT_ADDRESS *addr, unsigned int next_max) {
    const unsigned char *d = (const unsigned char *)packet + packet_len - data_len;
    const unsigned int record_len = 5u + ((unsigned int)d[3] << 8 | d[4]);
    const ULONGLONG now = GetTickCount64();
    unsigned int next_len = record_len - data_len;
    hello_slot_t *slot = slot_find(key);

    if (slot && slot->state == SLOT_MATCHED) {
        if (slot->first_seq == seq && now - slot->time < HELLO_REMEMBER_MS)
            return HELLO_MATCH;
        slot->state = SLOT_FREE; // the same port is used for a new connection
    }
    else if (slot) {
        slot_release(w_filter, slot, 0, SLOT_FREE);
        return HELLO_NONE;
    }

    /* The next packet should be big and would be skipped by the driver filter,
     * do not wait for it or it will be sent before the held one. */
    if (next_len > data_len)
        next_len = data_len;
    if (record_len > HELLO_MAX_DATA || (next_max && next_len >= next_max))
        return HELLO_NONE;

    /* Take a free slot or the oldest one */
    slot = &slots[0];
    for (int i = 0; i < HELLO_SLOTS; i++) {
        if (slots[i].state == SLOT_FREE) {
            slot = &slots[i];
            break;
        }
        if (slots[i].time < slot->time)
            slot = &slots[i];
    }
    slot_release(w_filter, slot, 0, SLOT_FREE);

    slot->key = *key;
    slot->first_seq = slot->next_seq = seq;
    slot->record_len = record_len;
    slot->data_len = 0;
    slot->time = now;
    if (!slot_add(slot, packet, packet_len, data_len, addr))
        return HELLO_NONE;
    slot->state = SLOT_PENDING;
    pending_count++;
    return HELLO_HELD;
}

enum hello_result_e hello_continue(HANDLE w_filter, const hello_key_t *key, uint32_t seq,
                                   const char *packet, UINT packet_len, UINT data_len,
                                   const WINDIVERT_ADDRESS *addr,
                                   const char **data, unsigned int *total_len, int *complete) {
    hello_slot_t *slot;
    unsigned int offset = 0;

    if (!pending_count)
        return HELLO_NONE;
    slot = slot_find(key);
    if (!slot || slot->state != SLOT_PENDING)
        return HELLO_NONE;
    if (seq != slot->next_seq || !slot_add(slot, packet, packet_len, data_len, addr)) {
        // Something unusual, let everything go in the original order
        slot_release(w_filter, slot, 0, SLOT_FREE);
        return HELLO_NONE;
    }

    for (int i = 0; i < slot->count; i++) {
        memcpy(combined + offset,
               slot->packets[i].buf + slot->packets[i].len - slot->packets[i].data_len,
               slot->packets[i].data_len);
        offset += slot->packets[i].data_len;
    }
    current = slot;
    *data = combined;
    *total_len = offset;
    *complete = offset >= slot->record_len || slot->count == HELLO_MAX_PACKETS;
    return HELLO_HELD;
}

void hello_decide(HANDLE w_filter, int match) {
    if (!current)
        return;
    if (match) {
        ready = current;
        ready_first_returned = 0;
    } else {
        slot_release(w_filter, current, 0, SLOT_FREE);
    }
    current = NULL;
}

/* Receive a packet, but do not hold the pending ones longer than the timeout. */
static BOOL recv_with_timeout(HANDLE w_filter, char *packet, UINT packet_size,
                              UINT *packet_len, WINDIVERT_ADDRESS *addr) {
    static HANDLE event = NULL;
    OVERLAPPED overlapped;
    UINT addr_len = sizeof(*addr);
    DWORD received = 0;

    if (!event)
        event = CreateEvent(NULL, TRUE, FALSE, NULL);
    if (!event) {
        flush_pending(w_filter, 0);
        return WinDivertRecv(w_filter, packet, packet_size, packet_len, addr);
    }

    memset(&overlapped, 0, sizeof(overlapped));
    ResetEvent(event);
    overlapped.hEvent = event;
    if (WinDivertRecvEx(w_filter, packet, packet_size, packet_len, 0, addr, &addr_len, &overlapped))
        return TRUE;
    if (GetLastError() != ERROR_IO_PENDING)
        return FALSE;
    if (WaitForSingleObject(event, HELLO_TIMEOUT_MS) == WAIT_TIMEOUT)
        flush_pending(w_filter, 0);
    if (!GetOverlappedResult(w_filter, &overlapped, &received, TRUE))
        return FALSE;
    *packet_len = received;
    return TRUE;
}

BOOL hello_next_packet(HANDLE w_filter, char *packet, UINT packet_size, UINT *packet_len,
                       WINDIVERT_ADDRESS *addr, int *forced) {
    *forced = FALSE;
    if (ready) {
        if (!ready_first_returned && ready->packets[0].len <= packet_size) {
            memcpy(packet, ready->packets[0].buf, ready->packets[0].len);
            *packet_len = ready->packets[0].len;
            *addr = ready->packets[0].addr;
            ready_first_returned = 1;
            *forced = TRUE;
            return TRUE;
        }
        // The first one is already handled, now send the others
        slot_release(w_filter, ready, 1, SLOT_MATCHED);
        ready->time = GetTickCount64();
        ready = NULL;
    }
    if (pending_count)
        flush_pending(w_filter, HELLO_TIMEOUT_MS);
    if (pending_count)
        return recv_with_timeout(w_filter, packet, packet_size, packet_len, addr);
    return WinDivertRecv(w_filter, packet, packet_size, packet_len, addr);
}
