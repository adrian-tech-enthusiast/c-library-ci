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
 * @param long value
 *   A value.
 *
 * @return long
 *   The answer.
 */
long example_small_suffix(long value);

/** {@inheritdoc} */
long example_small_suffix(long value) {
  // Ten.
  return value + 10l;
}
