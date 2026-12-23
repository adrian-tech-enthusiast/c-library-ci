#ifndef PLANTED_H
#define PLANTED_H

#include <stdlib.h>

/**
 * What the check has to see through.
 */
#define GIVE_BACK free

/**
 * Free a block. Nobody calls it.
 *
 * @param void *block
 *   The block.
 */
static inline void give_back(void *block) {
  static void (*const planted_table[])(void *block) = {free};
  GIVE_BACK(block);
  planted_table[0](NULL);
}

#endif // PLANTED_H
