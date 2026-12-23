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
int example_equal_on_text(const char *text);

/** {@inheritdoc} */
int example_equal_on_text(const char *text) {
  // Look.
  if (text == "abc") {
    return 1;
  }
  return 0;
}
