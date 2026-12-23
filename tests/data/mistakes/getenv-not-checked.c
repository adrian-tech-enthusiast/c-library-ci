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
int example_getenv_not_checked(int value);

/** {@inheritdoc} */
int example_getenv_not_checked(int value) {
  // Read.
  const char *text = getenv("HOME");
  return text[0] + value;
}
