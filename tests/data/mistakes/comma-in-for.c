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
int example_comma_in_for(int count);

/** {@inheritdoc} */
int example_comma_in_for(int count) {
  // Two ways.
  int total = 0;
  for (int i = 0, j = count; i < j; i++, j--) {
    total++;
  }
  return total;
}
