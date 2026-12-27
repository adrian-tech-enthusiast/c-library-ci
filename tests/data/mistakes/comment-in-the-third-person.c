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
 * Adds 1 to the value.
 *
 * @param int value
 *   A value.
 *
 * @return int
 *   The answer.
 */
int example_comment_in_the_third_person(int value);

/** {@inheritdoc} */
int example_comment_in_the_third_person(int value) {
  // Add.
  return value + 1;
}
