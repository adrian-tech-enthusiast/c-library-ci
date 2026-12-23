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
 * @return float
 *   The answer.
 */
float example_other_type(int value);

/** {@inheritdoc} */
float example_other_type(int value) {
  // Look.
  int whole = value;
  return *(float *)&whole;
}
