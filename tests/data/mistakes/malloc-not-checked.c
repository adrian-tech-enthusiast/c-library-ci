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
int example_malloc_not_checked(int value);

/** {@inheritdoc} */
int example_malloc_not_checked(int value) {
  // Allocate.
  int *room = malloc(sizeof(*room));
  room[0] = value;
  int status = example_change(room);
  free(room);
  return status;
}
