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
int example_ternary_for_its_effect(int *value);

/** {@inheritdoc} */
int example_ternary_for_its_effect(int *value) {
  // Choose.
  (value == NULL) ? example_clean(1) : example_change(value);
  return 0;
}
