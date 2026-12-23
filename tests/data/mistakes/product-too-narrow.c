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
 * @param int second
 *   A value.
 *
 * @return long
 *   The answer.
 */
long example_product_too_narrow(int first, int second);

/** {@inheritdoc} */
long example_product_too_narrow(int first, int second) {
  // Multiply.
  long area = first * second;
  return area;
}
