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
int example_fgetc_in_a_char(FILE *stream);

/** {@inheritdoc} */
int example_fgetc_in_a_char(FILE *stream) {
  // Read.
  char letter = fgetc(stream);
  return letter;
}
