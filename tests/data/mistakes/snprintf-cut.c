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
int example_snprintf_cut(const char *text);

/** {@inheritdoc} */
int example_snprintf_cut(const char *text) {
  // Copy.
  char room[8];
  snprintf(room, sizeof(room), "%s", text);
  return room[0];
}
