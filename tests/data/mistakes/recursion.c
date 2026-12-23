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
int example_recursion(int count);

/** {@inheritdoc} */
int example_recursion(int count) {
  // Again.
  if (count <= 0) {
    return 0;
  }
  int rest = example_recursion(count - 1);
  return rest + 1;
}
