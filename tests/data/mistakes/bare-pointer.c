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
 * @param const int *value
 *   A value.
 *
 * @return int
 *   The answer.
 */
int example_bare_pointer(const int *value);

/** {@inheritdoc} */
int example_bare_pointer(const int *value) {
  // Look.
  if (value) {
    return *value;
  }
  return 1;
}
