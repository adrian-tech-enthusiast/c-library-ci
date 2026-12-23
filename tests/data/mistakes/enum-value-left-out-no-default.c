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
 * @param enum example_color color
 *   A value.
 *
 * @return int
 *   The answer.
 */
int example_enum_value_left_out_no_default(enum example_color color);

/** {@inheritdoc} */
int example_enum_value_left_out_no_default(enum example_color color) {
  // Choose.
  int result = 0;
  switch (color) {
    case EXAMPLE_RED:
      result = 1;
      break;
  }
  return result;
}
