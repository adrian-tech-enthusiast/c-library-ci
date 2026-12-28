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
int example_use_after_free(int value);

/** {@inheritdoc} */
int example_use_after_free(int value) {
  // Free.
  int *room = malloc(sizeof(*room));
  if (room == NULL) {
    return 1;
  }
  *room = value;
  free(room);
  return *room;
}
