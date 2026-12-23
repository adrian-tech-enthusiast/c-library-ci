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
int example_counter_changed_in_the_body(int count);

/** {@inheritdoc} */
int example_counter_changed_in_the_body(int count) {
  // Skip.
  int total = 0;
  for (int i = 0; i < count; i++) {
    total++;
    i++;
  }
  return total;
}
