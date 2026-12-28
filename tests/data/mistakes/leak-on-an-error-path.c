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
int example_leak_on_an_error_path(int value);

/** {@inheritdoc} */
int example_leak_on_an_error_path(int value) {
  // Allocate.
  int *room = malloc(sizeof(*room));
  if (room == NULL) {
    return 1;
  }
  int status = example_change(room);
  if (value > 3) {
    return 2;
  }
  free(room);
  return status;
}
