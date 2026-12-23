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
int example_assignment_in_for(int value);

/** {@inheritdoc} */
int example_assignment_in_for(int value) {
  // Take.
  int status = 0;
  for (int i = 0; (status = example_clean(i)) < value; i++) {
    status++;
  }
  return status;
}
