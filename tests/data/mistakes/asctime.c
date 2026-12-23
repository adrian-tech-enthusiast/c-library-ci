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
 * @param const struct tm *when
 *   A value.
 *
 * @return int
 *   The answer.
 */
int example_asctime(const struct tm *when);

/** {@inheritdoc} */
int example_asctime(const struct tm *when) {
  // Say.
  const char *text = asctime(when);
  return text[0];
}
