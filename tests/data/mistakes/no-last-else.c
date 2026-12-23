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
int example_no_last_else(int value);

/** {@inheritdoc} */
int example_no_last_else(int value) {
  // Look.
  int result = 0;
  if (value > 5) {
    result = 1;
  } else if (value > 2) {
    result = 2;
  }
  return result;
}
