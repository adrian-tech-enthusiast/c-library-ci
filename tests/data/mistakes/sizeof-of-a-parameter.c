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
 * @param const int *values
 *   A value.
 *
 * @return size_t
 *   The answer.
 */
size_t example_sizeof_of_a_parameter(const int *values);

/** {@inheritdoc} */
size_t example_sizeof_of_a_parameter(const int *values) {
  // Size.
  if (values == NULL) {
    return 0;
  }
  return sizeof(values) / sizeof(values[0]);
}
