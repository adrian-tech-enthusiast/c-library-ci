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
int example_question_with_a_comparison(double value);

/** {@inheritdoc} */
int example_question_with_a_comparison(double value) {
  // Look.
  if (isnan(value) != 0) {
    return 2;
  }
  return 1;
}
