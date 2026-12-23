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
 * @param int *values
 *   A value.
 *
 * @return int
 *   The answer.
 */
int example_plus_plus_in_an_index(int *values);

/** {@inheritdoc} */
int example_plus_plus_in_an_index(int *values) {
  // Fill.
  if (values == NULL) {
    return 1;
  }
  int i = 0;
  values[i++] = 3;
  return i;
}
