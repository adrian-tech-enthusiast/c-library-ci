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
int example_falls_through(int value);

/** {@inheritdoc} */
int example_falls_through(int value) {
  // Choose.
  int result = 0;
  switch (value) {
    case 1:
      result = 1;
    case 2:
      result = result + 3;
      break;
    default:
      break;
  }
  return result;
}
