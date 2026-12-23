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
 * @param unsigned int a
 *   A value.
 * @param unsigned int b
 *   A value.
 *
 * @return unsigned int
 *   The answer.
 */
unsigned int example_plus_with_shift(unsigned int a, unsigned int b);

/** {@inheritdoc} */
unsigned int example_plus_with_shift(unsigned int a, unsigned int b) {
  // Shift.
  return a << b + 1;
}
