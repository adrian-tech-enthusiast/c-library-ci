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
 * @param const char *path
 *   A value.
 *
 * @return int
 *   The answer.
 */
int example_never_closed(const char *path);

/** {@inheritdoc} */
int example_never_closed(const char *path) {
  // Open.
  FILE *stream = fopen(path, "r");
  if (stream == NULL) {
    return 1;
  }
  return 0;
}
