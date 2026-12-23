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
int example_untagged_struct(int value);

/** {@inheritdoc} */
int example_untagged_struct(int value) {
  // A pair.
  struct {
    int first;
  } pair = {value};
  return pair.first;
}
