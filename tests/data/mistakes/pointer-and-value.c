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
int example_pointer_and_value(int value);

/** {@inheritdoc} */
int example_pointer_and_value(int value) {
  // Two.
  int *first = &value, second = 2;
  return *first + second;
}
