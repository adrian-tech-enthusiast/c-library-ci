#ifndef PLANTED_H
#define PLANTED_H

#include <stdlib.h>

#define GIVE_BACK free

/**
 * A table that no source uses.
 */
static void (*const planted_table[])(void *block) = {free};

/**
 * Free a block. Nobody calls it.
 *
 * @param void *block
 *   The block.
 */
static inline void give_back(void *block) {
  GIVE_BACK(block);
}

#endif // PLANTED_H
