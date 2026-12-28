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
 * @param const struct example_padded *first
 *   A value.
 * @param const struct example_padded *second
 *   A value.
 *
 * @return int
 *   The answer.
 */
int example_memcmp_of_structs(const struct example_padded *first, const struct example_padded *second);

/** {@inheritdoc} */
int example_memcmp_of_structs(const struct example_padded *first, const struct example_padded *second) {
  // Compare.
  if (memcmp(first, second, sizeof(*first)) == 0) {
    return 1;
  }
  return 0;
}
