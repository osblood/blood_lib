/* The packed files, put in the program as they are. */
#include <stdint.h>

#ifdef __APPLE__
#define NAME "_docgen_assets_pack"
#define END_LABEL "Ldocgen_assets_end"
#define BEGIN ".section __TEXT,__const\n"
#define END "\n.text\n"
#else
#define NAME "docgen_assets_pack"
#define END_LABEL ".Ldocgen_assets_end"
#define BEGIN ".pushsection .rodata\n"
#define END "\n.popsection\n"
#endif
/* The size is worked out here, not from two addresses: the linker of a Mac may move what has a name. */
__asm__(BEGIN ".balign 16\n" NAME ":\n.incbin \"pack.bin\"\n" END_LABEL ":\n"
        ".balign 8\n" NAME "_len:\n.quad " END_LABEL " - " NAME "\n" END);
extern const uint8_t docgen_assets_pack[] __attribute__((visibility("hidden")));
extern const uint64_t docgen_assets_pack_len __attribute__((visibility("hidden")));

uint64_t docgen_assets_size(void) { return docgen_assets_pack_len; }

/* Copies `len` bytes from `at` of the pack, and says how many that were. */
uint64_t docgen_assets_copy(uint8_t *out, uint64_t len, uint64_t at) {
    if (at > docgen_assets_pack_len) return 0;
    if (len > docgen_assets_pack_len - at) len = docgen_assets_pack_len - at;
    __builtin_memcpy(out, docgen_assets_pack + at, len);
    return len;
}
