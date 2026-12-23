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
 * @param int *value
 *   A value.
 *
 * @return int
 *   The answer.
 */
int example_call_with_an_effect_after_and(int *value);

/** {@inheritdoc} */
int example_call_with_an_effect_after_and(int *value) {
  // Take.
  if ((value != NULL) && (example_change(value) == 1)) {
    return 1;
  }
  return 0;
}
