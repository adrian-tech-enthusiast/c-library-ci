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
 * @param double value
 *   A value.
 *
 * @return int
 *   The answer.
 */
int example_comment_in_front_of_a_comment(double value);

/** {@inheritdoc} */
/** {@inheritdoc} */
int example_comment_in_front_of_a_comment(double value) {
  // Look.
  return (value > 1.0) ? 2 : 1;
}
