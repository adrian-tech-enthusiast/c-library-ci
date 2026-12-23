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
 * @param size_t count
 *   A value.
 *
 * @return size_t
 *   The answer.
 */
size_t example_product_wraps(size_t count);

/** {@inheritdoc} */
size_t example_product_wraps(size_t count) {
  // The bytes.
  size_t bytes = count * sizeof(double);
  return bytes;
}
