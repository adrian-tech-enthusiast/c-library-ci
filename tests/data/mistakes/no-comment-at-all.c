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
int example_no_comment_at_all(int value);

/** {@inheritdoc} */
int example_no_comment_at_all(int value) {
  int first = value * 3;
  int second = first + 2;
  int third = second * first;
  return third;
}
