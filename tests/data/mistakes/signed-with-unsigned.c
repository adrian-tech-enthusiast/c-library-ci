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
 * @param int first
 *   A value.
 * @param size_t second
 *   A value.
 *
 * @return int
 *   The answer.
 */
int example_signed_with_unsigned(int first, size_t second);

/** {@inheritdoc} */
int example_signed_with_unsigned(int first, size_t second) {
  // Compare.
  if (first < second) {
    return 1;
  }
  return 0;
}
