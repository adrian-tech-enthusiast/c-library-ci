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
 * @param int value
 *   A value.
 *
 * @return int
 *   The answer.
 */
int example_large_local(int value);

/** {@inheritdoc} */
int example_large_local(int value) {
  // A row.
  int row[100000];
  memset(row, value, sizeof(row));
  return row[value];
}
