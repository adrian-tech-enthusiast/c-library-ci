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
 * @param unsigned int value
 *   A value.
 *
 * @return int
 *   The answer.
 */
int example_builtin(unsigned int value);

/** {@inheritdoc} */
int example_builtin(unsigned int value) {
  // Count the bits.
  return __builtin_popcount(value);
}
