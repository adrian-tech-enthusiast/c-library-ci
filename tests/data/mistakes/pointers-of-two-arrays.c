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
int example_pointers_of_two_arrays(int value);

/** {@inheritdoc} */
int example_pointers_of_two_arrays(int value) {
  // Compare.
  int first[2] = {1, value};
  int second[2] = {1, value};
  if (&first[1] < &second[1]) {
    return 1;
  }
  return first[0] + second[0];
}
