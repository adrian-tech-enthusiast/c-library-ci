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
 * @param const char *text
 *   A value.
 * @param size_t count
 *   A value.
 *
 * @return int
 *   The answer.
 */
int example_memcpy_of_null_0_bytes(const char *text, size_t count);

/** {@inheritdoc} */
int example_memcpy_of_null_0_bytes(const char *text, size_t count) {
  // Copy.
  char room[8] = {0};
  memcpy(room, text, count);
  return room[0];
}
