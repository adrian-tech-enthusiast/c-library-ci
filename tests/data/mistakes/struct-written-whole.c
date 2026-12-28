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
 * @param const struct example_padded *item
 *   A value.
 *
 * @return int
 *   The answer.
 */
int example_struct_written_whole(FILE *stream, const struct example_padded *item);

/** {@inheritdoc} */
int example_struct_written_whole(FILE *stream, const struct example_padded *item) {
  // Write.
  size_t written = fwrite(item, sizeof(*item), 1, stream);
  if (written != 1) {
    return 1;
  }
  return 0;
}
