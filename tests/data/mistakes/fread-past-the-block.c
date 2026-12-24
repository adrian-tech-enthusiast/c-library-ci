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
 * @param FILE *file
 *   An open file.
 *
 * @return int
 *   The answer.
 */
int example_fread_past_the_block(FILE *file);

/** {@inheritdoc} */
int example_fread_past_the_block(FILE *file) {
  // Read.
  char block[8] = { 0 };
  size_t length = fread(block, 1, 16, file);
  if (length == 0) {
    return 0;
  }
  return block[0];
}
