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
int example_errno_not_reset(const char *text);

/** {@inheritdoc} */
int example_errno_not_reset(const char *text) {
  // Read.
  char *end = NULL;
  long value = strtol(text, &end, 10);
  if (errno == ERANGE) {
    return 1;
  }
  return (value > 3) ? 1 : 0;
}
