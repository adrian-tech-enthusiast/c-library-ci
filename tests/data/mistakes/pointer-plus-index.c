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
 * @param const int *values
 *   A value.
 *
 * @return int
 *   The answer.
 */
int example_pointer_plus_index(const int *values);

/** {@inheritdoc} */
int example_pointer_plus_index(const int *values) {
  // Read.
  if (values == NULL) {
    return 1;
  }
  return *(values + 2);
}
