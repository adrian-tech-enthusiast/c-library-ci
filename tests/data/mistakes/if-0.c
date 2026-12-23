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
int example_if_0(int count);

/** {@inheritdoc} */
int example_if_0(int count) {
  // Never.
  if (0) {
    return count;
  }
  return 0;
}
