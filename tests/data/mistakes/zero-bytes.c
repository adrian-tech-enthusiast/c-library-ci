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
 * @return void*
 *   The answer.
 */
void *example_zero_bytes(size_t count);

/** {@inheritdoc} */
void *example_zero_bytes(size_t count) {
  // Allocate.
  return malloc(count);
}
