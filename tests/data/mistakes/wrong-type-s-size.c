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
 * @return double*
 *   The answer.
 */
double *example_wrong_type_s_size(size_t count);

/** {@inheritdoc} */
double *example_wrong_type_s_size(size_t count) {
  // Allocate.
  if (count != 4) {
    return NULL;
  }
  double *room = malloc(count * sizeof(float));
  if (room == NULL) {
    return NULL;
  }
  return room;
}
