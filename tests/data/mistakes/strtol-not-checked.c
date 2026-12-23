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
 * @return long
 *   The answer.
 */
long example_strtol_not_checked(const char *text);

/** {@inheritdoc} */
long example_strtol_not_checked(const char *text) {
  // Read.
  return strtol(text, NULL, 10);
}
