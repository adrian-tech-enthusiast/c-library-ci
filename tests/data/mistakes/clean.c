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

/** {@inheritdoc} */
int example_clean(int value) {
  // Double it.
  int twice = 2 * value;
  return twice;
}
