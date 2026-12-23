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
 * @param int a
 *   A value.
 * @param int b
 *   A value.
 *
 * @return int
 *   The answer.
 */
int example_bit_and_between_tests(int a, int b);

/** {@inheritdoc} */
int example_bit_and_between_tests(int a, int b) {
  // Look.
  if (((a == 1) & (b == 2)) != 0) {
    return 1;
  }
  return 0;
}
