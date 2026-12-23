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
 * @param FILE *stream
 *   A value.
 *
 * @return int
 *   The answer.
 */
int example_fread_unused(FILE *stream);

/** {@inheritdoc} */
int example_fread_unused(FILE *stream) {
  // Read.
  char room[4] = {0};
  fread(room, 1, 4, stream);
  return room[0];
}
