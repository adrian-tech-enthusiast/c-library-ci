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
 * @param int count
 *   A value.
 *
 * @return int
 *   The answer.
 */
int example_counter_too_small(int count);

/** {@inheritdoc} */
int example_counter_too_small(int count) {
  // Count.
  int total = 0;
  for (unsigned char i = 0; i < count; i++) {
    total++;
    if (total > 1000) {
      return 1;
    }
  }
  return total;
}
