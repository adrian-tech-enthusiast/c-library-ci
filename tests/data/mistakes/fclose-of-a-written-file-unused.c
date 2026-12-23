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
 * @param const char *path
 *   A value.
 *
 * @return int
 *   The answer.
 */
int example_fclose_of_a_written_file_unused(const char *path);

/** {@inheritdoc} */
int example_fclose_of_a_written_file_unused(const char *path) {
  // Write.
  FILE *stream = fopen(path, "w");
  if (stream == NULL) {
    return 1;
  }
  if (fputs("a", stream) == EOF) {
    fclose(stream);
    return 1;
  }
  fclose(stream);
  return 0;
}
