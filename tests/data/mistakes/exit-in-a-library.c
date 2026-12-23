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
int example_exit_in_a_library(int value);

/** {@inheritdoc} */
int example_exit_in_a_library(int value) {
  // Stop.
  if (value > 0) {
    exit(1);
  }
  return 0;
}
