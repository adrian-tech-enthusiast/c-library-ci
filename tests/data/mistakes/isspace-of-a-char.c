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
int example_isspace_of_a_char(const char *text);

/** {@inheritdoc} */
int example_isspace_of_a_char(const char *text) {
  // Look.
  if (isspace(text[0]) != 0) {
    return 1;
  }
  return 0;
}
