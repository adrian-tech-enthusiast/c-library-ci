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
 * @param unsigned int count
 *   A value.
 *
 * @return int
 *   The answer.
 */
int example_wrong_format_for_unsigned(unsigned int count);

/** {@inheritdoc} */
int example_wrong_format_for_unsigned(unsigned int count) {
  // Print.
  return printf("%d\n", count);
}
