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
 * @param ...
 *   A value.
 *
 * @return int
 *   The answer.
 */
int example_variadic(int count, ...);

/** {@inheritdoc} */
int example_variadic(int count, ...) {
  // Count.
  return count;
}
