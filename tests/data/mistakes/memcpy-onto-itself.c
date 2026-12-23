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
int example_memcpy_onto_itself(int count);

/** {@inheritdoc} */
int example_memcpy_onto_itself(int count) {
  // Shift.
  char room[8] = "abcdefg";
  memcpy(&room[1], &room[0], (size_t)count);
  return room[1];
}
