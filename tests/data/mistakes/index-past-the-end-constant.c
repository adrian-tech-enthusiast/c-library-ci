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
int example_index_past_the_end_constant(int value);

/** {@inheritdoc} */
int example_index_past_the_end_constant(int value) {
  // Read.
  int row[3] = {1, 2, value};
  return row[3];
}
