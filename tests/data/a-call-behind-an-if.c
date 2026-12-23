#include <stdlib.h>

void forget(void *block);

/**
 * Free a block on a machine that isn't this one.
 *
 * @param void *block
 *   The block.
 */
void forget(void *block) {
#ifdef ANOTHER_MACHINE
  free(block);
#else
  (void)block;
#endif
}
