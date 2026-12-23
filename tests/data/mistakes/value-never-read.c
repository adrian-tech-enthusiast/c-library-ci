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
int example_value_never_read(int value);

/** {@inheritdoc} */
int example_value_never_read(int value) {
  // Nothing.
  int other = 3;
  other = value;
  other = 5;
  return other;
}
