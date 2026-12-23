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
 * @param size_t count
 *   A value.
 *
 * @return int
 *   The answer.
 */
int example_cast_without_a_check(size_t count);

/** {@inheritdoc} */
int example_cast_without_a_check(size_t count) {
  // Convert.
  int total = (int)count;
  return total;
}
