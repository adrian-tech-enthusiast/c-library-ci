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
 * @return const char*
 *   The answer.
 */
const char *example_0_for_null(int value);

/** {@inheritdoc} */
const char *example_0_for_null(int value) {
  // Nothing.
  const char *text = 0;
  if (value == 1) {
    text = "a";
  }
  return text;
}
