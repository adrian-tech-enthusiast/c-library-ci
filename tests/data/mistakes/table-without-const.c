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
 * The weights.
 */
static int example_weights[2] = {1, 2};

/**
 * Read one.
 *
 * @return int
 *   It.
 */
static int read_weight(void) {
  return example_weights[1];
}
