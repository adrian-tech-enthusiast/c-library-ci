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
 * @return char*
 *   The answer.
 */
char *example_strdup(const char *text);

/** {@inheritdoc} */
char *example_strdup(const char *text) {
  // Copy.
  return strdup(text);
}
