/*
 * expcobol.c - the C bridge between COBOL programs and libexponentialcms (see expcobol.h).
 *
 * Conversion rules, the same for every record (README "Records and truncation"):
 *  - A string is copied as UTF-8, or as ISO-8859-1 with EXP-CTL-CHARSET LATIN1 (a character outside Latin-1 becomes
 *    '?'), and filled with spaces. One longer than its field is cut at the last whole character that fits; the
 *    record's TRUNC counts it. Control characters (newline, tab) become spaces in a record field.
 *  - An integer is PIC S9(n) SIGN LEADING SEPARATE; one with more digits is set to all nines and counted.
 *  - A number is PIC S9(n)V9(m) SIGN LEADING SEPARATE, rounded to m decimals.
 *  - A boolean is Y or N, a space when absent; a null integer, number or group sets its -IND to Y.
 *  - A list keeps the first OCCURS values; -CNT says how many; a longer list is counted.
 *  - A value the record cannot hold field by field (a free object, a union, a list of lists) is compact JSON text,
 *    cut like a string.
 *  - A content's "fields" object becomes the field table: NAME, KIND (string, number, boolean, null, object,
 *    array), TEXT, LEN (the length of the whole text) and CUT (Y when TEXT holds only its beginning). The text of a
 *    field is: a string as it is; a number as written; true or false; for an object its "text" (rich text: the
 *    plain text), else "url", "name", "title" or "value", else the object as compact JSON; for a list the text of
 *    each element joined by "; ". EXPCFTXT returns the whole text, in chunks.
 *
 * SPDX-FileCopyrightText: 2026 7x (se7enx.com), Exponential Foundation and 7x
 * SPDX-License-Identifier: MIT OR LGPL-2.1-or-later OR GPL-2.0-or-later
 */
#include "expcobol_gen.h"

#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define EXPCOB_MAX_CLIENTS 16

typedef struct ExpCobSlot {
    ExpClient *client;
    int latin1;
    ExpContent *content;       /* the last answer of EXPCGETC/EXPCGETR/EXPCGETL/EXPCRSLV, for EXPCFTXT */
    ExpContentPage *page;      /* the last answer of EXPCLIST/EXPCSRCH */
} ExpCobSlot;

static ExpCobSlot slots[EXPCOB_MAX_CLIENTS];

/* ------------------------------------------------------------------------------------------- fixed-length fields */

static void put_spaces(unsigned char *dst, long size)
{
    memset(dst, ' ', (size_t)size);
}

/* Unsigned digits, zero-filled; a value too wide becomes all nines. Returns 1 when it was cut. */
static int put_digits(unsigned char *dst, long size, unsigned long long v)
{
    long i;
    int cut = 0;
    unsigned long long max = 0;
    for (i = 0; i < size && i < 19; i++)
        max = max * 10 + 9;
    if (v > max) {
        v = max;
        cut = 1;
    }
    for (i = size - 1; i >= 0; i--) {
        dst[i] = (unsigned char)('0' + (int)(v % 10));
        v /= 10;
    }
    return cut;
}

/* PIC S9(digits) SIGN LEADING SEPARATE: '+' or '-', then the digits. */
static int put_signed(unsigned char *dst, int digits, long long v)
{
    unsigned long long a;
    dst[0] = v < 0 ? '-' : '+';
    a = v < 0 ? (unsigned long long)(-(v + 1)) + 1 : (unsigned long long)v;
    return put_digits(dst + 1, digits, a);
}

/* The text of a fixed field without trailing spaces (and NULs), as a new string; NULL when it is all spaces. */
static char *field_text(const unsigned char *src, long size)
{
    long n = size;
    char *s;
    while (n > 0 && (src[n - 1] == ' ' || src[n - 1] == '\0'))
        n--;
    if (n == 0)
        return NULL;
    s = (char *)malloc((size_t)n + 1);
    if (s == NULL)
        return NULL;
    memcpy(s, src, (size_t)n);
    s[n] = '\0';
    return s;
}

/* A number of a DISPLAY field (unsigned, or with a leading or trailing sign); 0 when there are no digits. */
static long long field_number(const unsigned char *src, long size)
{
    long long v = 0;
    int negative = 0;
    long i;
    for (i = 0; i < size; i++) {
        if (src[i] >= '0' && src[i] <= '9')
            v = v * 10 + (src[i] - '0');
        else if (src[i] == '-')
            negative = 1;
    }
    return negative ? -v : v;
}

/* --------------------------------------------------------------------------------------------- strings and text */

typedef struct Buf {
    char *data;
    size_t len, cap;
    int failed;
} Buf;

static void buf_add(Buf *b, const char *s, size_t n)
{
    if (b->failed)
        return;
    if (b->len + n + 1 > b->cap) {
        size_t cap = b->cap ? b->cap * 2 : 256;
        char *d;
        while (cap < b->len + n + 1)
            cap *= 2;
        d = (char *)realloc(b->data, cap);
        if (d == NULL) {
            b->failed = 1;
            return;
        }
        b->data = d;
        b->cap = cap;
    }
    memcpy(b->data + b->len, s, n);
    b->len += n;
    b->data[b->len] = '\0';
}

static void buf_str(Buf *b, const char *s)
{
    buf_add(b, s, strlen(s));
}

static void json_quoted(Buf *b, const char *s)
{
    char esc[8];
    buf_add(b, "\"", 1);
    for (; *s; s++) {
        unsigned char ch = (unsigned char)*s;
        if (ch == '"' || ch == '\\') {
            esc[0] = '\\';
            esc[1] = (char)ch;
            buf_add(b, esc, 2);
        } else if (ch < 0x20) {
            sprintf(esc, "\\u%04x", ch);
            buf_add(b, esc, 6);
        } else {
            buf_add(b, s, 1);
        }
    }
    buf_add(b, "\"", 1);
}

static void json_compact(Buf *b, const ExpJson *n)
{
    const ExpJson *c;
    switch (n->type) {
    case EXP_JSON_NULL: buf_str(b, "null"); break;
    case EXP_JSON_TRUE: buf_str(b, "true"); break;
    case EXP_JSON_FALSE: buf_str(b, "false"); break;
    case EXP_JSON_NUMBER: buf_str(b, n->string ? n->string : "0"); break;
    case EXP_JSON_STRING: json_quoted(b, n->string ? n->string : ""); break;
    case EXP_JSON_ARRAY:
    case EXP_JSON_OBJECT:
        buf_str(b, n->type == EXP_JSON_ARRAY ? "[" : "{");
        for (c = n->child; c; c = c->next) {
            if (c != n->child)
                buf_str(b, ",");
            if (n->type == EXP_JSON_OBJECT) {
                json_quoted(b, c->key ? c->key : "");
                buf_str(b, ":");
            }
            json_compact(b, c);
        }
        buf_str(b, n->type == EXP_JSON_ARRAY ? "]" : "}");
        break;
    }
}

static const char *kind_name(const ExpJson *n)
{
    if (n == NULL)
        return "null";
    switch (n->type) {
    case EXP_JSON_NULL: return "null";
    case EXP_JSON_TRUE:
    case EXP_JSON_FALSE: return "boolean";
    case EXP_JSON_NUMBER: return "number";
    case EXP_JSON_STRING: return "string";
    case EXP_JSON_ARRAY: return "array";
    default: return "object";
    }
}

/* The text of a field value (the rules at the top of this file). */
static void text_of(Buf *b, const ExpJson *n)
{
    static const char *const prefer[] = {"text", "url", "name", "title", "value"};
    const ExpJson *c;
    size_t i;
    if (n == NULL)
        return;
    switch (n->type) {
    case EXP_JSON_NULL: break;
    case EXP_JSON_TRUE: buf_str(b, "true"); break;
    case EXP_JSON_FALSE: buf_str(b, "false"); break;
    case EXP_JSON_NUMBER: buf_str(b, n->string ? n->string : "0"); break;
    case EXP_JSON_STRING: buf_str(b, n->string ? n->string : ""); break;
    case EXP_JSON_ARRAY:
        for (c = n->child; c; c = c->next) {
            if (c != n->child)
                buf_str(b, "; ");
            text_of(b, c);
        }
        break;
    case EXP_JSON_OBJECT:
        for (i = 0; i < sizeof prefer / sizeof prefer[0]; i++) {
            c = exp_json_get(n, prefer[i]);
            if (c != NULL && c->type == EXP_JSON_STRING) {
                buf_str(b, c->string);
                return;
            }
        }
        json_compact(b, n);
        break;
    }
}

/* text in the client's character set, as a new string. */
static char *convert(const char *text, int latin1)
{
    size_t n = strlen(text);
    char *s = (char *)malloc(n + 1);
    if (s == NULL)
        return NULL;
    memcpy(s, text, n + 1);
    if (latin1)
        exp_utf8_to_latin1(s);
    return s;
}

/* How many of the first len bytes of s fit in size without splitting a UTF-8 character. */
static size_t fit(const char *s, size_t len, size_t size, int latin1)
{
    size_t cut;
    if (len <= size)
        return len;
    cut = size;
    if (!latin1)
        while (cut > 0 && ((unsigned char)s[cut] & 0xC0) == 0x80)
            cut--;
    return cut;
}

/* Copies text into a PIC X(size) field; returns 1 when it was cut. Control characters become spaces. */
static int put_string(unsigned char *dst, long size, const char *text, int latin1, size_t *full)
{
    char *s;
    size_t len, n, i;
    put_spaces(dst, size);
    if (full)
        *full = 0;
    if (text == NULL)
        return 0;
    s = convert(text, latin1);
    if (s == NULL)
        return 1;
    len = strlen(s);
    n = fit(s, len, (size_t)size, latin1);
    for (i = 0; i < n; i++)
        dst[i] = (unsigned char)s[i] < 0x20 ? ' ' : (unsigned char)s[i];
    free(s);
    if (full)
        *full = len;
    return n < len;
}

/* --------------------------------------------------------------------------------------------------- records */

typedef struct Fill {
    int latin1;
    long cut;
} Fill;

static void init_items(const ExpCobItem *items, int n, unsigned char *base);

static void init_value(const ExpCobItem *it, unsigned char *dst)
{
    switch (it->kind) {
    case 'I':
    case 'N':
        put_signed(dst, it->digits + it->scale, 0);
        break;
    case 'O':
        init_items(it->sub, it->nsub, dst);
        break;
    case 'J':
        put_spaces(dst, it->size);
        break;
    case 'F':
        put_spaces(dst, 64 + 8);
        put_digits(dst + 72, 9, 0);
        dst[81] = 'N';
        put_spaces(dst + 82, it->text);
        break;
    default:
        put_spaces(dst, it->size);
    }
}

static void init_items(const ExpCobItem *items, int n, unsigned char *base)
{
    int i;
    long e;
    for (i = 0; i < n; i++) {
        const ExpCobItem *it = &items[i];
        if (it->count_off >= 0)
            put_digits(base + it->count_off, 4, 0);
        if (it->null_off >= 0)
            base[it->null_off] = 'Y';
        for (e = 0; e < (it->occurs ? it->occurs : 1); e++)
            init_value(it, base + it->off + e * it->size);
    }
}

static void fill_items(Fill *f, const ExpCobItem *items, int n, unsigned char *base, const ExpJson *object);

static void fill_value(Fill *f, const ExpCobItem *it, unsigned char *dst, const ExpJson *v)
{
    if (v == NULL || v->type == EXP_JSON_NULL)
        return;
    switch (it->kind) {
    case 'S':
        if (v->type == EXP_JSON_STRING || v->type == EXP_JSON_NUMBER)
            f->cut += put_string(dst, it->size, v->string, f->latin1, NULL);
        break;
    case 'I':
        if (v->type == EXP_JSON_NUMBER)
            f->cut += put_signed(dst, it->digits, v->string ? strtoll(v->string, NULL, 10) : (long long)v->number);
        break;
    case 'N':
        if (v->type == EXP_JSON_NUMBER) {
            double scaled = v->number * pow(10.0, it->scale);
            double limit = pow(10.0, it->digits + it->scale);
            if (scaled >= limit || scaled <= -limit) {
                f->cut++;
                scaled = scaled < 0 ? -(limit - 1) : limit - 1;
            }
            put_signed(dst, it->digits + it->scale, (long long)(scaled < 0 ? scaled - 0.5 : scaled + 0.5));
        }
        break;
    case 'B':
        if (v->type == EXP_JSON_TRUE || v->type == EXP_JSON_FALSE)
            dst[0] = v->type == EXP_JSON_TRUE ? 'Y' : 'N';
        break;
    case 'O':
        if (v->type == EXP_JSON_OBJECT)
            fill_items(f, it->sub, it->nsub, dst, v);
        break;
    case 'J': {
        Buf b = {NULL, 0, 0, 0};
        json_compact(&b, v);
        f->cut += put_string(dst, it->size, b.data ? b.data : "", f->latin1, NULL);
        free(b.data);
        break;
    }
    }
}

static void fill_fields(Fill *f, const ExpCobItem *it, unsigned char *base, const ExpJson *object)
{
    const ExpJson *m;
    long count = 0;
    if (object == NULL || object->type != EXP_JSON_OBJECT)
        return;
    for (m = object->child; m; m = m->next) {
        unsigned char *e;
        Buf b = {NULL, 0, 0, 0};
        size_t full = 0;
        if (count == it->occurs) {
            f->cut++;
            break;
        }
        e = base + it->off + count * it->size;
        f->cut += put_string(e, 64, m->key, 0, NULL);
        put_string(e + 64, 8, kind_name(m), 0, NULL);
        text_of(&b, m);
        if (put_string(e + 82, it->text, b.data ? b.data : "", f->latin1, &full)) {
            e[81] = 'Y';
            f->cut++;
        }
        put_digits(e + 72, 9, (unsigned long long)full);
        free(b.data);
        count++;
    }
    put_digits(base + it->count_off, 4, (unsigned long long)count);
}

static void fill_items(Fill *f, const ExpCobItem *items, int n, unsigned char *base, const ExpJson *object)
{
    int i;
    for (i = 0; i < n; i++) {
        const ExpCobItem *it = &items[i];
        const ExpJson *v = it->json != NULL ? exp_json_get(object, it->json) : object;
        if (it->kind == 'F') {
            fill_fields(f, it, base, v);
        } else if (it->occurs) {
            long count = 0;
            const ExpJson *e;
            if (v != NULL && v->type == EXP_JSON_ARRAY) {
                for (e = v->child; e; e = e->next) {
                    if (count == it->occurs) {
                        f->cut++;
                        break;
                    }
                    fill_value(f, it, base + it->off + count * it->size, e);
                    count++;
                }
            }
            put_digits(base + it->count_off, 4, (unsigned long long)count);
        } else {
            if (it->null_off >= 0)
                base[it->null_off] = (v == NULL || v->type == EXP_JSON_NULL) ? 'Y' : 'N';
            fill_value(f, it, base + it->off, v);
        }
    }
}

/* ------------------------------------------------------------------------------------------------ the calls */

static void set_rc(unsigned char *ctl, int rc)
{
    put_digits(ctl + EXPCOB_CTL_RC, EXPCOB_CTL_RC_SIZE, (unsigned long long)rc);
}

static void set_message(unsigned char *ctl, const char *message)
{
    put_string(ctl + EXPCOB_CTL_MESSAGE, EXPCOB_CTL_MESSAGE_SIZE, message, 0, NULL);
}

static int usage(unsigned char *ctl, const char *message)
{
    set_rc(ctl, EXPCOB_RC_USAGE);
    put_digits(ctl + EXPCOB_CTL_HTTP_STATUS, EXPCOB_CTL_HTTP_STATUS_SIZE, 0);
    set_message(ctl, message);
    return EXPCOB_RC_USAGE;
}

static int slot_of(const unsigned char *ctl)
{
    long long h = field_number(ctl + EXPCOB_CTL_HANDLE, EXPCOB_CTL_HANDLE_SIZE);
    if (h < 1 || h > EXPCOB_MAX_CLIENTS || slots[h - 1].client == NULL)
        return -1;
    return (int)h - 1;
}

int EXPCOPEN(unsigned char *ctl)
{
    int i;
    char *url, *key, *siteaccess, *charset, *verify;
    long long timeout;
    ExpClient *client;
    put_string(ctl + EXPCOB_CTL_CLIENT_SCHEMA, EXPCOB_CTL_CLIENT_SCHEMA_SIZE, EXPCOB_SCHEMA_HASH, 0, NULL);
    put_string(ctl + EXPCOB_CTL_CLIENT_VERSION, EXPCOB_CTL_CLIENT_VERSION_SIZE, EXPCOB_VERSION, 0, NULL);
    put_string(ctl + EXPCOB_CTL_TRANSPORT, EXPCOB_CTL_TRANSPORT_SIZE, exp_net_transport(), 0, NULL);
    put_string(ctl + EXPCOB_CTL_SERVED_SCHEMA, EXPCOB_CTL_SERVED_SCHEMA_SIZE, NULL, 0, NULL);
    put_digits(ctl + EXPCOB_CTL_HANDLE, EXPCOB_CTL_HANDLE_SIZE, 0);
    for (i = 0; i < EXPCOB_MAX_CLIENTS && slots[i].client != NULL; i++)
        ;
    if (i == EXPCOB_MAX_CLIENTS)
        return usage(ctl, "no free client: close one with EXPCCLOS first");
    url = field_text(ctl + EXPCOB_CTL_BASE_URL, EXPCOB_CTL_BASE_URL_SIZE);
    if (url == NULL)
        return usage(ctl, "EXP-CTL-BASE-URL is empty");
    client = exp_client_new(url);
    free(url);
    if (client == NULL)
        return usage(ctl, "EXP-CTL-BASE-URL is not a valid http:// or https:// URL");
    key = field_text(ctl + EXPCOB_CTL_API_KEY, EXPCOB_CTL_API_KEY_SIZE);
    siteaccess = field_text(ctl + EXPCOB_CTL_SITEACCESS, EXPCOB_CTL_SITEACCESS_SIZE);
    charset = field_text(ctl + EXPCOB_CTL_CHARSET, EXPCOB_CTL_CHARSET_SIZE);
    verify = field_text(ctl + EXPCOB_CTL_VERIFY, EXPCOB_CTL_VERIFY_SIZE);
    timeout = field_number(ctl + EXPCOB_CTL_TIMEOUT, EXPCOB_CTL_TIMEOUT_SIZE);
    if (key)
        exp_client_set_api_key(client, key);
    if (siteaccess)
        exp_client_set_siteaccess(client, siteaccess);
    if (timeout > 0)
        exp_client_set_timeout(client, (int)timeout);
    if (verify && (verify[0] == 'N' || verify[0] == 'n'))
        exp_client_set_verify(client, 0);
    slots[i].client = client;
    slots[i].latin1 = charset != NULL && (charset[0] == 'L' || charset[0] == 'l' || strcmp(charset, "ISO-8859-1") == 0);
    slots[i].content = NULL;
    slots[i].page = NULL;
    free(key);
    free(siteaccess);
    free(charset);
    free(verify);
    put_digits(ctl + EXPCOB_CTL_HANDLE, EXPCOB_CTL_HANDLE_SIZE, (unsigned long long)(i + 1));
    put_digits(ctl + EXPCOB_CTL_HTTP_STATUS, EXPCOB_CTL_HTTP_STATUS_SIZE, 0);
    set_message(ctl, NULL);
    set_rc(ctl, EXPCOB_RC_OK);
    return EXPCOB_RC_OK;
}

int EXPCCLOS(unsigned char *ctl)
{
    int s = slot_of(ctl);
    if (s < 0)
        return usage(ctl, "the client is not open (EXP-CTL-HANDLE)");
    exp_free(slots[s].content);
    exp_free(slots[s].page);
    exp_client_free(slots[s].client);
    memset(&slots[s], 0, sizeof slots[s]);
    put_digits(ctl + EXPCOB_CTL_HANDLE, EXPCOB_CTL_HANDLE_SIZE, 0);
    set_message(ctl, NULL);
    set_rc(ctl, EXPCOB_RC_OK);
    return EXPCOB_RC_OK;
}

int expcob_begin(ExpCobCall *call, unsigned char *ctl, unsigned char *out, const ExpCobRecord *record)
{
    memset(call, 0, sizeof *call);
    call->ctl = ctl;
    call->out = out;
    call->record = record;
    put_digits(out, 4, 0);
    init_items(record->items, record->nitems, out);
    call->slot = slot_of(ctl);
    if (call->slot < 0) {
        call->rc = usage(ctl, "the client is not open (EXP-CTL-HANDLE): call EXPCOPEN first");
        return 0;
    }
    call->client = slots[call->slot].client;
    return 1;
}

int expcob_end(ExpCobCall *call, void *answer, const ExpJson *raw, int keep)
{
    int i, status;
    unsigned char *ctl = call->ctl;
    for (i = 0; i < call->nstrings; i++)
        free(call->strings[i]);
    if (call->client == NULL)
        return call->rc;
    status = exp_client_status(call->client);
    put_digits(ctl + EXPCOB_CTL_HTTP_STATUS, EXPCOB_CTL_HTTP_STATUS_SIZE, (unsigned long long)(status > 0 ? status : 0));
    put_string(ctl + EXPCOB_CTL_SERVED_SCHEMA, EXPCOB_CTL_SERVED_SCHEMA_SIZE,
               exp_client_served_schema(call->client), 0, NULL);
    put_string(ctl + EXPCOB_CTL_ETAG, EXPCOB_CTL_ETAG_SIZE, exp_client_etag(call->client), 0, NULL);
    {
        const ExpProblem *problem = exp_client_problem(call->client);
        put_string(ctl + EXPCOB_CTL_PROBLEM_CODE, EXPCOB_CTL_PROBLEM_CODE_SIZE, problem ? problem->code : NULL, 0, NULL);
        put_string(ctl + EXPCOB_CTL_PROBLEM_TYPE, EXPCOB_CTL_PROBLEM_TYPE_SIZE, problem ? problem->type : NULL, 0, NULL);
        put_string(ctl + EXPCOB_CTL_REQUEST_ID, EXPCOB_CTL_REQUEST_ID_SIZE, problem ? problem->request_id : NULL, 0,
                   NULL);
    }
    if (answer == NULL && exp_client_not_modified(call->client)) {
        set_message(ctl, "not modified: EXP-REQ-IF-NONE-MATCH is the current ETag");
        call->rc = EXPCOB_RC_NOT_MODIFIED;
        set_rc(ctl, call->rc);
        return call->rc;
    }
    if (answer == NULL) {
        set_message(ctl, exp_client_error(call->client));
        call->rc = status >= 400 && status < 500 ? EXPCOB_RC_REFUSED : EXPCOB_RC_FAILED;
        set_rc(ctl, call->rc);
        return call->rc;
    }
    {
        Fill f;
        f.latin1 = slots[call->slot].latin1;
        f.cut = 0;
        fill_items(&f, call->record->items, call->record->nitems, call->out, raw);
        put_digits(call->out, 4, (unsigned long long)f.cut);
        call->rc = f.cut ? EXPCOB_RC_TRUNCATED : EXPCOB_RC_OK;
    }
    if (keep == EXPCOB_SLOT_CONTENT) {
        exp_free(slots[call->slot].content);
        slots[call->slot].content = (ExpContent *)answer;
    } else if (keep == EXPCOB_SLOT_PAGE) {
        exp_free(slots[call->slot].page);
        slots[call->slot].page = (ExpContentPage *)answer;
    } else {
        exp_free(answer);
    }
    set_message(ctl, call->rc ? "a value did not fit its field and was cut (TRUNC)" : NULL);
    set_rc(ctl, call->rc);
    return call->rc;
}

const char *expcob_req_string(ExpCobCall *call, const unsigned char *field, long size)
{
    char *s;
    if (call->nstrings == EXPCOB_MAX_STRINGS)
        return NULL;
    s = field_text(field, size);
    if (s != NULL)
        call->strings[call->nstrings++] = s;
    return s;
}

const char *expcob_req_string_or(ExpCobCall *call, const unsigned char *field, long size, const unsigned char *other,
                                 long other_size)
{
    const char *s = expcob_req_string(call, field, size);
    return s != NULL ? s : expcob_req_string(call, other, other_size);
}

int expcob_req_bool(const unsigned char *field)
{
    return field[0] == 'Y' || field[0] == 'y' ? 1 : field[0] == 'N' || field[0] == 'n' ? 0 : -1;
}

/* The values of a comma separated field in a new block (kept with the call's strings): their count in *count. */
static char **split_list(ExpCobCall *call, const unsigned char *field, long size, long *count)
{
    char *text, *p, *start, *end, **list;
    long n = 1, i = 0;
    *count = 0;
    if (call->nstrings + 2 > EXPCOB_MAX_STRINGS)
        return NULL;
    text = field_text(field, size);
    if (text == NULL)
        return NULL;
    call->strings[call->nstrings++] = text;
    for (p = text; *p; p++)
        if (*p == ',')
            n++;
    list = (char **)malloc((size_t)n * sizeof(char *));
    if (list == NULL)
        return NULL;
    call->strings[call->nstrings++] = (char *)list;
    for (start = text;; start = p + 1) {
        p = strchr(start, ',');
        if (p != NULL)
            *p = '\0';
        while (*start == ' ')
            start++;
        end = start + strlen(start);
        while (end > start && end[-1] == ' ')
            *--end = '\0';
        if (*start != '\0')
            list[i++] = start;
        if (p == NULL)
            break;
    }
    *count = i;
    return list;
}

const char *const *expcob_req_list(ExpCobCall *call, const unsigned char *field, long size, long *count)
{
    return (const char *const *)split_list(call, field, size, count);
}

const long *expcob_req_longs(ExpCobCall *call, const unsigned char *field, long size, long *count)
{
    char **list = split_list(call, field, size, count);
    long *values, i;
    if (list == NULL || *count == 0)
        return NULL;
    values = (long *)malloc((size_t)*count * sizeof(long));
    if (values == NULL || call->nstrings == EXPCOB_MAX_STRINGS) {
        free(values);
        *count = 0;
        return NULL;
    }
    call->strings[call->nstrings++] = (char *)values;
    for (i = 0; i < *count; i++)
        values[i] = strtol(list[i], NULL, 10);
    return values;
}

long expcob_req_long(const unsigned char *field, int required)
{
    long long v = field_number(field, EXPCOB_INTEGER_LEN);
    if (v == 0 && !required)
        return EXP_UNSET;
    return (long)v;
}

long expcob_req_limit(const unsigned char *field, long capacity)
{
    long long v = field_number(field, EXPCOB_INTEGER_LEN);
    return (v <= 0 || v > capacity) ? capacity : (long)v;
}

/* The whole text of one field of the last content (item 0) or of item n of the last page, in chunks. */
int EXPCFTXT(unsigned char *ctl, int item, unsigned char *ft)
{
    int s = slot_of(ctl);
    const ExpJson *fields = NULL, *v;
    char *name, *text;
    Buf b = {NULL, 0, 0, 0};
    size_t len, offset, n;
    put_digits(ft + EXPCOB_FTX_CHUNK_LEN, EXPCOB_FTX_CHUNK_LEN_SIZE, 0);
    put_digits(ft + EXPCOB_FTX_TOTAL_LEN, EXPCOB_FTX_TOTAL_LEN_SIZE, 0);
    ft[EXPCOB_FTX_MORE] = 'N';
    put_spaces(ft + EXPCOB_FTX_KIND, EXPCOB_FTX_KIND_SIZE);
    put_spaces(ft + EXPCOB_FTX_CHUNK, EXPCOB_FTX_CHUNK_SIZE);
    if (s < 0)
        return usage(ctl, "the client is not open (EXP-CTL-HANDLE)");
    if (item == 0 && slots[s].content != NULL) {
        fields = slots[s].content->fields;
    } else if (item > 0 && slots[s].page != NULL && item <= slots[s].page->items_count) {
        fields = slots[s].page->items[item - 1]->fields;
    } else {
        set_rc(ctl, EXPCOB_RC_USAGE);
        set_message(ctl, item == 0 ? "no content was read on this client" : "no such item on the last page");
        return EXPCOB_RC_USAGE;
    }
    name = field_text(ft + EXPCOB_FTX_NAME, EXPCOB_FTX_NAME_SIZE);
    v = name ? exp_json_get(fields, name) : NULL;
    free(name);
    if (v == NULL) {
        set_rc(ctl, EXPCOB_RC_REFUSED);
        set_message(ctl, "the content has no field of that name (EXP-FTX-NAME)");
        return EXPCOB_RC_REFUSED;
    }
    put_string(ft + EXPCOB_FTX_KIND, EXPCOB_FTX_KIND_SIZE, kind_name(v), 0, NULL);
    text_of(&b, v);
    text = convert(b.data ? b.data : "", slots[s].latin1);
    free(b.data);
    if (text == NULL)
        return usage(ctl, "out of memory");
    len = strlen(text);
    offset = (size_t)field_number(ft + EXPCOB_FTX_OFFSET, EXPCOB_FTX_OFFSET_SIZE);
    if (offset > len)
        offset = len;
    n = fit(text + offset, len - offset, EXPCOB_FTX_CHUNK_SIZE, slots[s].latin1);
    if (n == 0 && len > offset)
        n = 1;   /* a chunk is never smaller than one character's first byte */
    memcpy(ft + EXPCOB_FTX_CHUNK, text + offset, n);
    put_digits(ft + EXPCOB_FTX_CHUNK_LEN, EXPCOB_FTX_CHUNK_LEN_SIZE, (unsigned long long)n);
    put_digits(ft + EXPCOB_FTX_TOTAL_LEN, EXPCOB_FTX_TOTAL_LEN_SIZE, (unsigned long long)len);
    ft[EXPCOB_FTX_MORE] = offset + n < len ? 'Y' : 'N';
    free(text);
    set_message(ctl, NULL);
    set_rc(ctl, EXPCOB_RC_OK);
    return EXPCOB_RC_OK;
}

/* 0 when LENGTH OF the record a program compiled agrees with the layout of this bridge, 16 when not. */
int EXPCLAYO(unsigned char *copybook, int length)
{
    char name[9];
    long want = -1;
    int i;
    memcpy(name, copybook, 8);
    name[8] = '\0';
    for (i = 7; i >= 0 && name[i] == ' '; i--)
        name[i] = '\0';
    if (strcmp(name, "EXPCTL") == 0)
        want = EXPCOB_CTL_LENGTH;
    else if (strcmp(name, "EXPREQ") == 0)
        want = EXPCOB_REQ_LENGTH;
    else if (strcmp(name, "EXPFTXT") == 0)
        want = EXPCOB_FTX_LENGTH;
    else
        for (i = 0; EXPCOB_RECORDS[i] != NULL; i++)
            if (strcmp(name, EXPCOB_RECORDS[i]->copybook) == 0)
                want = EXPCOB_RECORDS[i]->length;
    if (want != length) {
        fprintf(stderr, "expcobol: %s is %d bytes in the program, %ld in the bridge\n", name, length, want);
        return EXPCOB_RC_USAGE;
    }
    return EXPCOB_RC_OK;
}
