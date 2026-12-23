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
int example_read_before_a_value(int value);

/** {@inheritdoc} */
int example_read_before_a_value(int value) {
  // Choose.
  int result;
  if (value > 3) {
    result = 1;
  }
  return result;
}
