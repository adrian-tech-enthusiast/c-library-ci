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
 * @return int
 *   The answer.
 */
int example_bit_and_with_equal(unsigned int a, unsigned int b);

/** {@inheritdoc} */
int example_bit_and_with_equal(unsigned int a, unsigned int b) {
  // Look.
  if ((a & b == 1) != 0) {
    return 1;
  }
  return 0;
}
