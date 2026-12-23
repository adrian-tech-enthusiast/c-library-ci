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
 * @param int (*run)(int)
 *   A value.
 *
 * @return int
 *   The answer.
 */
int example_callback_not_checked(int (*run)(int));

/** {@inheritdoc} */
int example_callback_not_checked(int (*run)(int)) {
  // Run.
  return run(1);
}
