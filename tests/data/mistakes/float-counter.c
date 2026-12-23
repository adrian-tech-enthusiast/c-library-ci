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
 * @param int count
 *   A value.
 *
 * @return int
 *   The answer.
 */
int example_float_counter(int count);

/** {@inheritdoc} */
int example_float_counter(int count) {
  // Count.
  int total = count;
  for (double x = 0.0; x < 1.0; x += 0.1) {
    total++;
  }
  return total;
}
