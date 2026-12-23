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
 *
 * @return int
 *   The answer.
 */
int example_strncpy(const char *text);

/** {@inheritdoc} */
int example_strncpy(const char *text) {
  // Do.
  char room[8] = "a";
  strncpy(room, text, 7);
  return room[0];
}
