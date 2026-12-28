/* One call that does what `encode_all` of the Rust crate zstd 0.14.6 does, in one thread and
   without a checksum. The frame holds the content size only when that is below KNOWN; older
   versions of the crate never did that, and the size also steers how zstd packs. */
#include <stdatomic.h>
#include <stddef.h>
#include "zstd.h"

#define KNOWN (128u << 10)
/* For an input of unknown size zstd takes a table for 8 million places, 64 MB. An input of up to
   SMALL bytes only gets to its first 256 K places, and the output with a table of just that size is
   the same to the byte: a test holds that. */
#define SMALL (256u << 10)
#define SMALL_CHAIN 19

/* Making a context takes about as long as packing a block with it. While somebody packs many
   (between `keep` and `let_go`) up to IDLE of them wait for the next block. */
#define IDLE 4
static _Atomic(ZSTD_CCtx *) idle[IDLE];
static atomic_int users;

static ZSTD_CCtx *take(void) {
    for (int i = 0; i < IDLE; i++) {
        ZSTD_CCtx *c = atomic_exchange(&idle[i], NULL);
        if (c) return c;
    }
    return ZSTD_createCCtx();
}

static void give(ZSTD_CCtx *c) {
    if (atomic_load(&users) > 0 && !ZSTD_isError(ZSTD_CCtx_reset(c, ZSTD_reset_session_and_parameters))) {
        for (int i = 0; i < IDLE; i++) {
            ZSTD_CCtx *none = NULL;
            if (atomic_compare_exchange_strong(&idle[i], &none, c)) return;
        }
    }
    ZSTD_freeCCtx(c);
}

void foundry_zstd_keep(void) { atomic_fetch_add(&users, 1); }

void foundry_zstd_let_go(void) {
    if (atomic_fetch_sub(&users, 1) != 1) return;
    for (int i = 0; i < IDLE; i++) ZSTD_freeCCtx(atomic_exchange(&idle[i], NULL));
}

size_t foundry_zstd_bound(size_t n) { return ZSTD_compressBound(n) + 64; }

/* The bytes written to `out`, or 0 when it failed (`out` too small, no memory, a bad level). */
size_t foundry_zstd_compress(const unsigned char *in, size_t n, unsigned char *out, size_t cap, int level) {
    ZSTD_CCtx *ctx = take();
    if (!ctx) return 0;
    ZSTD_inBuffer src = { in, n, 0 };
    ZSTD_outBuffer dst = { out, cap, 0 };
    size_t left = ZSTD_CCtx_setParameter(ctx, ZSTD_c_compressionLevel, level);
    if (!ZSTD_isError(left) && n < KNOWN) left = ZSTD_CCtx_setPledgedSrcSize(ctx, n);
    else if (!ZSTD_isError(left) && n <= SMALL && level == 19) left = ZSTD_CCtx_setParameter(ctx, ZSTD_c_chainLog, SMALL_CHAIN);
    while (!ZSTD_isError(left) && src.pos < src.size) {
        size_t before = src.pos + dst.pos;
        left = ZSTD_compressStream2(ctx, &dst, &src, ZSTD_e_continue);
        if (src.pos + dst.pos == before) break;
    }
    int ok = !ZSTD_isError(left) && src.pos == src.size;
    if (ok) {
        ZSTD_inBuffer none = { NULL, 0, 0 };
        do {
            left = ZSTD_compressStream2(ctx, &dst, &none, ZSTD_e_end);
        } while (!ZSTD_isError(left) && left != 0 && dst.pos < dst.size);
        ok = left == 0;
    }
    give(ctx);
    return ok ? dst.pos : 0;
}
