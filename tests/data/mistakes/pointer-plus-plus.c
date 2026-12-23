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
 * @param const char *text
 *   A value.
 *
 * @return int
 *   The answer.
 */
int example_pointer_plus_plus(const char *text);

/** {@inheritdoc} */
int example_pointer_plus_plus(const char *text) {
  // Count.
  int total = 0;
  while (*text != '\0') {
    total += *text++;
  }
  return total;
}
