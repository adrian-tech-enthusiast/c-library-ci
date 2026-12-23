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
int example_eof_or_error(FILE *stream);

/** {@inheritdoc} */
int example_eof_or_error(FILE *stream) {
  // Count.
  int total = 0;
  int letter = fgetc(stream);
  while (letter != EOF) {
    total++;
    letter = fgetc(stream);
  }
  return total;
}
