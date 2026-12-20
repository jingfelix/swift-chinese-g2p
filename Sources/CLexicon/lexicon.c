#include "CLexicon.h"

/* Constant data is mapped from the binary on demand, like code: it is never copied
 * to the heap, and the system can drop its pages and read them again. */
__asm__(
    ".section __TEXT,__const\n"
    ".globl _chinese_g2p_lexicon\n"
    ".p2align 3\n"
    "_chinese_g2p_lexicon:\n"
    ".incbin \"lexicon.bin\"\n"
    ".text\n");

extern const unsigned char chinese_g2p_lexicon[];

const void *chinese_g2p_lexicon_start(void) { return chinese_g2p_lexicon; }
