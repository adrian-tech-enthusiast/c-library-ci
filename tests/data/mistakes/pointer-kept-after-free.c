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
int example_pointer_kept_after_free(struct example_owner *owner);

/** {@inheritdoc} */
int example_pointer_kept_after_free(struct example_owner *owner) {
  // Free.
  if (owner == NULL) {
    return 1;
  }
  free(owner->room);
  return 0;
}
