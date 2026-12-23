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
 * @param int first
 *   A value.
 * @param int second
 *   A value.
 *
 * @return int
 *   The answer.
 */
int example_division_by_0(int first, int second);

/** {@inheritdoc} */
int example_division_by_0(int first, int second) {
  // Divide.
  int share = first / second;
  return share;
}
