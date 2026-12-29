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
 * @param const int *items
 *   A value.
 * @param size_t count
 *   A value.
 *
 * @return int
 *   The answer.
 */
int example_address_made_from_null(const int *items, size_t count);

/** {@inheritdoc} */
int example_address_made_from_null(const int *items, size_t count) {
  // Look for the end.
  const int *end = &items[count];
  return end == NULL;
}
