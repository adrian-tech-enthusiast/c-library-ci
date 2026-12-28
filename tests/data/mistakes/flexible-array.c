#include <assert.h>
#include <ctype.h>
#include <errno.h>
#include <math.h>
#include <setjmp.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include "example.h"

/**
 * Open end.
 */
struct example_flexible {

  /**
   * @var int count.
   *   How many.
   */
  int count;
  /**
   * @var int values[].
   *   They.
   */
  int values[];
};

/**
 * Do what this case plants.
 *
 * @param const struct example_flexible *room
 *   A value.
 *
 * @return int
 *   The answer.
 */
int example_flexible_array(const struct example_flexible *room);

/** {@inheritdoc} */
int example_flexible_array(const struct example_flexible *room) {
  // Read.
  if (room == NULL) {
    return 1;
  }
  return room->count;
}
