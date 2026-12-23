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
const char *example_pointer_from_a_number(int value);

/** {@inheritdoc} */
const char *example_pointer_from_a_number(int value) {
  // Convert.
  if (value == 1) {
    return (const char *)(size_t)1;
  }
  return NULL;
}
