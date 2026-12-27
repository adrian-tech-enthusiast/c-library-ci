#ifndef PLANTED_H
#define PLANTED_H

#include <stdlib.h>

/**
 * What the check has to see through.
 */
#define GIVE_BACK free

/**
 * Gives a block back.
 *
 * @param void *block
 *   The block.
 */
typedef void (*planted_free_function)(void *block);

/**
 * Does something with a text.
 *
 * @param const char *text
 *   The text.
 *
 * @return int
 *   A number.
 */
typedef int (*planted_text_function)(const char *text);

/**
 * Free a block. Nobody calls it.
 *
 * @param void *block
 *   The block.
 */
static inline void give_back(void *block) {
  static const planted_free_function planted_table[] = {free};
  GIVE_BACK(block);
  planted_table[0](NULL);
}

#endif // PLANTED_H
