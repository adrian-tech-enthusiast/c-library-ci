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
int example_local_hides_a_parameter(int value);

/** {@inheritdoc} */
int example_local_hides_a_parameter(int value) {
  // Hide.
  for (int i = 0; i < 2; i++) {
    int value = i;
    if (value == 1) {
      return value;
    }
  }
  return value;
}
