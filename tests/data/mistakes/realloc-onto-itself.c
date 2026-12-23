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
 * Do what this case plants.
 *
 * @param struct example_owner *owner
 *   A value.
 *
 * @return int
 *   The answer.
 */
int example_realloc_onto_itself(struct example_owner *owner);

/** {@inheritdoc} */
int example_realloc_onto_itself(struct example_owner *owner) {
  // Grow.
  if (owner == NULL) {
    return 1;
  }
  owner->room = realloc(owner->room, 20);
  if (owner->room == NULL) {
    return 1;
  }
  return 0;
}
