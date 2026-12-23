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
int example_no_terminator(int value);

/** {@inheritdoc} */
int example_no_terminator(int value) {
  // Copy.
  char room[3] = {'a', 'b', 'c'};
  int length = (int)strlen(room);
  return length + value;
}
