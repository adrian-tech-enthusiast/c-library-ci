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
 * @param double value
 *   A value.
 *
 * @return int
 *   The answer.
 */
int example_bare_isnan(double value);

/** {@inheritdoc} */
int example_bare_isnan(double value) {
  // Look.
  if (isnan(value)) {
    return 2;
  }
  return 1;
}
