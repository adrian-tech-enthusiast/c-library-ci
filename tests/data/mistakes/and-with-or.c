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
 * @param int d
 *   A value.
 *
 * @return int
 *   The answer.
 */
int example_and_with_or(int a, int b, int d);

/** {@inheritdoc} */
int example_and_with_or(int a, int b, int d) {
  // Look.
  if (a == 1 && b == 2 || d == 3) {
    return 1;
  }
  return 0;
}
