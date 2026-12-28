/* The packed fonts, put in the program as they are. */
#include <stdint.h>

#ifdef __APPLE__
#define NAME "_blood_fonts_pack"
#define END_LABEL "Lblood_fonts_end"
#define BEGIN ".section __TEXT,__const\n"
#define END "\n.text\n"
#else
#define NAME "blood_fonts_pack"
#define END_LABEL ".Lblood_fonts_end"
#define BEGIN ".pushsection .rodata\n"
#define END "\n.popsection\n"
#endif
/* The size is worked out here, not from two addresses: the linker of a Mac may move what has a name. */
__asm__(BEGIN ".balign 16\n" NAME ":\n.incbin \"fonts.zst\"\n" END_LABEL ":\n"
        ".balign 8\n" NAME "_len:\n.quad " END_LABEL " - " NAME "\n" END);
extern const uint8_t blood_fonts_pack[] __attribute__((visibility("hidden")));
extern const uint64_t blood_fonts_pack_len __attribute__((visibility("hidden")));

uint64_t blood_fonts_size(void) { return blood_fonts_pack_len; }

/* Copies the start of the pack, as much as fits, and says how much that was. */
uint64_t blood_fonts_copy(uint8_t *out, uint64_t len) {
    if (len > blood_fonts_pack_len) len = blood_fonts_pack_len;
    __builtin_memcpy(out, blood_fonts_pack, len);
    return len;
}
