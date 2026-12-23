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
 * @param int first
 *   A value.
 * @param int second
 *   A value.
 *
 * @return double
 *   The answer.
 */
double example_int_division(int first, int second);

/** {@inheritdoc} */
double example_int_division(int first, int second) {
  // The mean.
  double mean = first / second;
  return mean;
}
