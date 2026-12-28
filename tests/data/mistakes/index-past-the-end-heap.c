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
 * @param int count
 *   A value.
 *
 * @return int
 *   The answer.
 */
int example_index_past_the_end_heap(int count);

/** {@inheritdoc} */
int example_index_past_the_end_heap(int count) {
  // Read.
  int *row = malloc(3 * sizeof(*row));
  if (row == NULL) {
    return 1;
  }
  memset(row, 0, 3 * sizeof(*row));
  int copy = row[count];
  free(row);
  return copy;
}
