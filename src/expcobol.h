/*
 * expcobol.h - the C bridge between COBOL programs and libexponentialcms.
 *
 * COBOL calls the entry points (EXPCOPEN, EXPCGETC, EXPCLIST, ... EXPCCLOS) with its records BY REFERENCE: the
 * control block (copy/EXPCTL.cpy), the request (copy/EXPREQ.cpy) and the record of the answer (copy/EXPCONT.cpy,
 * EXPPAGE.cpy, ...). libexponentialcms does HTTP, TLS and JSON; this bridge copies each answer, field by field, into
 * the fixed-length record at the offsets scripts/generate.py computed from the contract. COBOL never sees JSON.
 *
 * Every entry point returns the return code (GnuCOBOL puts it in RETURN-CODE) and writes it to EXP-CTL-RC:
 *    0  done
 *    2  not modified: EXP-REQ-IF-NONE-MATCH is the current ETag (HTTP 304); the record is not filled
 *    4  done, but something did not fit its field and was cut (the record's TRUNC says how many values)
 *    8  the server refused the request (HTTP 4xx: not found, forbidden, bad request); EXP-CTL-MESSAGE says why,
 *       EXP-CTL-PROBLEM-CODE, -PROBLEM-TYPE and -REQUEST-ID carry the problem (RFC 9457)
 *   12  no answer: network, TLS, HTTP 5xx or an answer that is not the contract's JSON
 *   16  the call itself was wrong: the client is not open, no free handle, a URL that is not valid
 *
 * SPDX-FileCopyrightText: 2026 7x (se7enx.com), Exponential Foundation and 7x
 * SPDX-License-Identifier: MIT OR LGPL-2.1-or-later OR GPL-2.0-or-later
 */
#ifndef EXPCOBOL_H
#define EXPCOBOL_H

#include <stddef.h>

#include "exponential/exp_client.h"

#define EXPCOB_RC_OK 0
#define EXPCOB_RC_NOT_MODIFIED 2
#define EXPCOB_RC_TRUNCATED 4
#define EXPCOB_RC_REFUSED 8
#define EXPCOB_RC_FAILED 12
#define EXPCOB_RC_USAGE 16

/* One field of a record. kind: S string (PIC X), I integer, N number, B boolean (Y/N), O group, F field table,
 * J JSON text (a value the record cannot hold field by field, as compact JSON). */
typedef struct ExpCobItem {
    const char *json;          /* the property name in the contract; NULL: the whole answer */
    char kind;
    long off;                  /* the byte offset of the (first) value, relative to the enclosing group */
    long size;                 /* the bytes of one value */
    long occurs;               /* 0: one value; n: a list of at most n values, size bytes apart */
    long count_off;            /* the PIC 9(4) count of a list, -1 */
    long null_off;             /* the Y/N null indicator, -1 */
    int digits;                /* I and N: the digits before the decimal point */
    int scale;                 /* N: the digits after it */
    long text;                 /* F: the length of TEXT */
    const struct ExpCobItem *sub;
    int nsub;
} ExpCobItem;

typedef struct ExpCobRecord {
    const char *copybook;
    long length;               /* LENGTH OF the 01 record */
    const ExpCobItem *items;
    int nitems;
} ExpCobRecord;

enum { EXPCOB_SLOT_NONE, EXPCOB_SLOT_CONTENT, EXPCOB_SLOT_PAGE };

#define EXPCOB_MAX_STRINGS 32

/* The state of one call of an entry point. */
typedef struct ExpCobCall {
    unsigned char *ctl;
    unsigned char *out;
    const ExpCobRecord *record;
    int slot;                  /* the handle's index, -1 */
    ExpClient *client;
    int rc;
    char *strings[EXPCOB_MAX_STRINGS];
    int nstrings;
} ExpCobCall;

int expcob_begin(ExpCobCall *call, unsigned char *ctl, unsigned char *out, const ExpCobRecord *record);
int expcob_end(ExpCobCall *call, void *answer, const ExpJson *raw, int keep);
const char *expcob_req_string(ExpCobCall *call, const unsigned char *field, long size);
long expcob_req_long(const unsigned char *field, int required);
long expcob_req_limit(const unsigned char *field, long capacity);
/* The text of field, or when it is spaces the text of other (two parameters that carry the same value). */
const char *expcob_req_string_or(ExpCobCall *call, const unsigned char *field, long size, const unsigned char *other,
                                 long other_size);
/* Y: 1, N: 0, anything else: -1 (not given). */
int expcob_req_bool(const unsigned char *field);
/* A list: the values of field separated by commas (spaces around them dropped); NULL and 0 when it is spaces. */
const char *const *expcob_req_list(ExpCobCall *call, const unsigned char *field, long size, long *count);
const long *expcob_req_longs(ExpCobCall *call, const unsigned char *field, long size, long *count);

/* The entry points COBOL calls (generated ones are in expcobol_gen.c). */
int EXPCOPEN(unsigned char *ctl);
int EXPCCLOS(unsigned char *ctl);
int EXPCFTXT(unsigned char *ctl, int item, unsigned char *text);
int EXPCLAYO(unsigned char *copybook, int length);

#endif
