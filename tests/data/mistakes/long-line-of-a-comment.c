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
 * Give the value back as it is, whatever it may be, and in every case that anybody could name to us.
 *
 * @param int value
 *   A value.
 *
 * @return int
 *   The answer.
 */
int example_long_line_of_a_comment(int value);

/** {@inheritdoc} */
int example_long_line_of_a_comment(int value) {
  // Nothing to do.
  return value;
}
