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
 * @return double
 *   The answer.
 */
double example_local_hides_a_library_function(double value);

/** {@inheritdoc} */
double example_local_hides_a_library_function(double value) {
  // Hide.
  double log = value;
  return log;
}
