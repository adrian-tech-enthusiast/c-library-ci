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
 * @param int value
 *   A value.
 *
 * @return int
 *   The answer.
 */
int example_assert_with_an_effect(int value);

/** {@inheritdoc} */
int example_assert_with_an_effect(int value) {
  // Look.
  int i = value;
  assert(i++ > 0);
  return i;
}
